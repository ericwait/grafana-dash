#!/usr/bin/env python3
"""
Single source of truth for the Fleet Glance dashboard (Systems/Fleet/).

7 panels:
  Row 1 (y=0, h=4):  Bobcat CPU% | Lion CPU% | Tiger CPU%    (3 stat tiles)
  Row 2 (y=4, h=4):  Bobcat Mem% | Lion Mem% | Tiger Mem%    (3 stat tiles)
  Row 3 (y=8, h=8):  CPU history across all three machines   (time series)

Uses shared panel factories from grafana_panels.py at the project root.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from grafana_panels import (  # noqa: E402
    stat_panel,
    timeseries_panel,
    dashboard_envelope,
    run_validation,
    write_json,
)

BASE = Path(__file__).parent.resolve()


# ---------- Panel grid layout (24-wide) --------------------------------------
# Machine-column layout, equal heights: each column has exactly 4 stat
# slots (CPU, Memory, Disk(s), Last Seen). Bobcat consolidates its three
# disks into a single bargauge tile (Root/NVMe/Drobo as 3 horizontal
# bars) so it occupies the same row real estate as Lion's single C: and
# Tiger's single Vol 1 tile.
#
# Column 1 (Bobcat, x= 0, w=8)   Column 2 (Lion, x= 8, w=8)
# Column 3 (Tiger,  x=16, w=8)
#
#  y=  Bobcat                     Lion             Tiger
#  --  -------                    ----             -----
#   0  CPU                         CPU              CPU
#   4  Memory                      Memory           Memory
#   8  [Root|NVMe|Drobo bargauge]  C:               Volume 1
#  12  Last Seen                   Last Seen        Last Seen
#  16  CPU history (full width, h=8)
#  24  Net history (full width, h=8)

GRID_BOBCAT_CPU   = {"h": 4, "w": 8,  "x":  0, "y":  0}
GRID_LION_CPU     = {"h": 4, "w": 8,  "x":  8, "y":  0}
GRID_TIGER_CPU    = {"h": 4, "w": 8,  "x": 16, "y":  0}

GRID_BOBCAT_MEM   = {"h": 4, "w": 8,  "x":  0, "y":  4}
GRID_LION_MEM     = {"h": 4, "w": 8,  "x":  8, "y":  4}
GRID_TIGER_MEM    = {"h": 4, "w": 8,  "x": 16, "y":  4}

GRID_BOBCAT_DISKS = {"h": 4, "w": 8,  "x":  0, "y":  8}
GRID_LION_DSK     = {"h": 4, "w": 8,  "x":  8, "y":  8}
GRID_TIGER_DSK    = {"h": 4, "w": 8,  "x": 16, "y":  8}

GRID_BOBCAT_LIV   = {"h": 4, "w": 8,  "x":  0, "y": 12}
GRID_LION_LIV     = {"h": 4, "w": 8,  "x":  8, "y": 12}
GRID_TIGER_LIV    = {"h": 4, "w": 8,  "x": 16, "y": 12}

GRID_CPU_HIST     = {"h": 8, "w": 24, "x":  0, "y": 16}
GRID_NET_HIST     = {"h": 8, "w": 24, "x":  0, "y": 24}


# ---------- Shared threshold presets -----------------------------------------

# CPU: a workstation under sustained load isn't unusual; thresholds are
# meant to flag "something is hot, look here" not "alarm".
CPU_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 50.0},
    {"color": "orange", "value": 75.0},
    {"color": "red",    "value": 90.0},
]

# Memory pressure thresholds are looser at the low end (a NAS expectedly
# pre-allocates buffer/cache, so 60% used isn't alarming) and tighter
# at the top (>95% is genuinely close to OOM).
MEM_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 70.0},
    {"color": "orange", "value": 85.0},
    {"color": "red",    "value": 95.0},
]

# Disk pressure: same shape as memory. Most filesystems get noticeably
# slower past 85% full; outright failure typically at 95-98%.
DISK_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 70.0},
    {"color": "orange", "value": 85.0},
    {"color": "red",    "value": 95.0},
]

# Liveness: seconds since last data point.
# Bobcat/lion: Telegraf interval is 10s, so anything under 30s is healthy.
# Tiger: SNMP scrape is 30s, so the threshold is shifted out.
LIVENESS_THRESHOLDS_FAST = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 30.0},
    {"color": "orange", "value": 120.0},
    {"color": "red",    "value": 300.0},
]
LIVENESS_THRESHOLDS_SNMP = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 60.0},
    {"color": "orange", "value": 180.0},
    {"color": "red",    "value": 600.0},
]


# ---------- Panel definitions ------------------------------------------------

panels = [
    # Row 1 -- CPU stats
    stat_panel(
        panel_id=1,
        title="Bobcat CPU",
        description=(
            "Intel MacBook (Docker host + InfluxDB + Grafana + HAOS). "
            "Reports via Telegraf inputs.cpu, cpu=cpu-total row. Sustained "
            ">75% suggests Immich AI or HAOS VM is hot."
        ),
        flux_text=(BASE / "01_bobcat_cpu.flux").read_text(),
        unit="percent",
        thresholds_steps=CPU_THRESHOLDS,
        decimals=1,
        gridpos=GRID_BOBCAT_CPU,
    ),
    stat_panel(
        panel_id=2,
        title="Lion CPU",
        description=(
            "Alienware x17 R1 (Windows 11). Reports via Telegraf "
            "inputs.cpu. Steady highs are normal during ML inference / "
            "Steam play; sustained spikes warrant a look at LHM thermals."
        ),
        flux_text=(BASE / "02_lion_cpu.flux").read_text(),
        unit="percent",
        thresholds_steps=CPU_THRESHOLDS,
        decimals=1,
        gridpos=GRID_LION_CPU,
    ),
    stat_panel(
        panel_id=3,
        title="Tiger CPU",
        description=(
            "Synology DS1819+ scraped via SNMP from bobcat. UCD-SNMP-MIB "
            "publishes usage_idle but not usage_active; we compute "
            "100 - idle. Anything sustained >25% on a Synology is unusual "
            "and worth checking what is running."
        ),
        flux_text=(BASE / "03_tiger_cpu.flux").read_text(),
        unit="percent",
        thresholds_steps=CPU_THRESHOLDS,
        decimals=1,
        gridpos=GRID_TIGER_CPU,
    ),

    # Row 2 -- Memory stats
    stat_panel(
        panel_id=4,
        title="Bobcat Memory",
        description=(
            "Telegraf inputs.mem used_percent on macOS. macOS reports "
            "high values normally because file cache counts as used; "
            "the >95% threshold targets genuine memory pressure (swap "
            "active)."
        ),
        flux_text=(BASE / "04_bobcat_mem.flux").read_text(),
        unit="percent",
        thresholds_steps=MEM_THRESHOLDS,
        decimals=1,
        gridpos=GRID_BOBCAT_MEM,
    ),
    stat_panel(
        panel_id=5,
        title="Lion Memory",
        description=(
            "Telegraf inputs.mem used_percent on Windows. Includes file "
            "cache. ML inference workloads can spike this fast; sustained "
            ">85% warrants checking which model is loaded."
        ),
        flux_text=(BASE / "05_lion_mem.flux").read_text(),
        unit="percent",
        thresholds_steps=MEM_THRESHOLDS,
        decimals=1,
        gridpos=GRID_LION_MEM,
    ),
    stat_panel(
        panel_id=6,
        title="Tiger Memory",
        description=(
            "Computed from SNMP UCD-SNMP-MIB: (total_kib - available_kib) "
            "/ total_kib * 100. DSM does aggressive buffer/cache; values "
            "in the 50-70% range during normal operation are expected."
        ),
        flux_text=(BASE / "06_tiger_mem.flux").read_text(),
        unit="percent",
        thresholds_steps=MEM_THRESHOLDS,
        decimals=1,
        gridpos=GRID_TIGER_MEM,
    ),

    # Row 3 -- Disks (one tile per column, all at the same y position so
    # the row aligns across machines. Bobcat uses a multi-query stat
    # panel: three separate Flux queries (refIds A, B, C), each renaming
    # its _value column to a friendly label. Grafana renders each query
    # result as its own mini-tile inside the panel with its own
    # threshold-driven color.)
    stat_panel(
        panel_id=7,
        title="Bobcat Disks",
        description=(
            "Root (APFS /), NVMe stick (/Volumes/nvmeStick, ~1.8 TB), "
            "and Drobo DAS (/Volumes/Drobo, ~96 TiB) shown as three "
            "labeled mini-tiles within one panel. Each is its own query "
            "(refId A/B/C) that renames _value to the volume label, so "
            "the tile shows that label + its value, colored by the "
            "shared disk thresholds."
        ),
        flux_text=[
            (BASE / "08_bobcat_disk.flux").read_text(),
            (BASE / "15_bobcat_disk_nvme.flux").read_text(),
            (BASE / "16_bobcat_disk_drobo.flux").read_text(),
        ],
        unit="percent",
        thresholds_steps=DISK_THRESHOLDS,
        decimals=1,
        gridpos=GRID_BOBCAT_DISKS,
        orientation="auto",           # let Grafana pick layout for the
                                      # panel aspect ratio (h=4, w=8)
    ),
    stat_panel(
        panel_id=8,
        title="Lion C:",
        description=(
            "C: drive used %. Telegraf on Windows tags the path as "
            "\"\\C:\" (backslash + drive letter + colon). Lion also "
            "publishes \\D:; add a sibling panel if you want that one "
            "tracked here."
        ),
        flux_text=(BASE / "09_lion_disk.flux").read_text(),
        unit="percent",
        thresholds_steps=DISK_THRESHOLDS,
        decimals=1,
        gridpos=GRID_LION_DSK,
    ),
    stat_panel(
        panel_id=9,
        title="Tiger Volume 1",
        description=(
            "Volume 1 (the main RAID) used %. Computed from SNMP "
            "used_blocks / size_blocks * 100 because UCD-SNMP-MIB does "
            "not publish a used_percent field directly."
        ),
        flux_text=(BASE / "10_tiger_disk.flux").read_text(),
        unit="percent",
        thresholds_steps=DISK_THRESHOLDS,
        decimals=1,
        gridpos=GRID_TIGER_DSK,
    ),

    # Row 4 -- Last Seen / liveness stats (aligned at y=12 across all three
    # machine columns so the row is scannable for "is X writing data?")
    stat_panel(
        panel_id=10,
        title="Bobcat Last Seen",
        description=(
            "Seconds since bobcat last wrote any internal_agent metric. "
            "Telegraf interval is 10s, so anything under ~30s is healthy. "
            "Spikes mean Telegraf is stuck or the machine is offline."
        ),
        flux_text=(BASE / "11_bobcat_lastseen.flux").read_text(),
        unit="s",
        thresholds_steps=LIVENESS_THRESHOLDS_FAST,
        decimals=0,
        gridpos=GRID_BOBCAT_LIV,
    ),
    stat_panel(
        panel_id=11,
        title="Lion Last Seen",
        description=(
            "Seconds since lion last wrote any internal_agent metric. "
            "Lion is a laptop -- expect minutes/hours when the lid is "
            "closed or it is suspended."
        ),
        flux_text=(BASE / "12_lion_lastseen.flux").read_text(),
        unit="s",
        thresholds_steps=LIVENESS_THRESHOLDS_FAST,
        decimals=0,
        gridpos=GRID_LION_LIV,
    ),
    stat_panel(
        panel_id=12,
        title="Tiger Last Seen",
        description=(
            "Seconds since tiger last had SNMP data scraped successfully. "
            "Bobcat scrapes tiger every 30s, so the green band is wider "
            "than the bobcat/lion liveness tiles."
        ),
        flux_text=(BASE / "13_tiger_lastseen.flux").read_text(),
        unit="s",
        thresholds_steps=LIVENESS_THRESHOLDS_SNMP,
        decimals=0,
        gridpos=GRID_TIGER_LIV,
    ),

    # Row 5 -- CPU history time series
    timeseries_panel(
        panel_id=13,
        title="Fleet CPU History",
        description=(
            "CPU usage % over the dashboard time range, one line per "
            "machine. Bobcat and Lion use Telegraf-native usage_active; "
            "Tiger computes 100 - usage_idle from SNMP. Lines are renamed "
            "(set _field) to friendly labels for the legend."
        ),
        flux_text=(BASE / "07_fleet_cpu_history.flux").read_text(),
        unit="percent",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "yellow", "value": 50.0},
            {"color": "orange", "value": 75.0},
            {"color": "red",    "value": 90.0},
        ],
        gridpos=GRID_CPU_HIST,
        fill_opacity=8,
        line_interpolation="smooth",
        line_width=2,
        legend_visible=True,
    ),

    # Row 6 -- Network throughput history time series
    timeseries_panel(
        panel_id=14,
        title="Fleet Network Throughput",
        description=(
            "Combined rx+tx bytes per second across ALL network interfaces "
            "per machine. Computed via derivative() over the cumulative "
            "bytes_recv / bytes_sent counters from Telegraf inputs.net and "
            "tiger SNMP IF-MIB::ifXTable. Unit is bytes/sec (auto-formats "
            "to KB/s, MB/s as needed)."
        ),
        flux_text=(BASE / "14_fleet_net_history.flux").read_text(),
        unit="Bps",
        thresholds_steps=[{"color": "blue", "value": None}],
        gridpos=GRID_NET_HIST,
        fill_opacity=8,
        line_interpolation="smooth",
        line_width=2,
        legend_visible=True,
    ),
]


# ---------- Drill-down navigation --------------------------------------------
# Each machine's column of tiles links to that machine's drill-down dashboard
# so clicking any Bobcat/Lion/Tiger metric jumps straight into deep inspection.
# The link is a per-field data link (the stat value becomes clickable) that
# carries the current time range via the ${__url_time_range} macro. The
# full-width history panels (13, 14) span all machines, so they get no
# single-machine link -- the top-of-dashboard nav dropdown covers those.

DRILLDOWN_UID = {
    "bobcat": "systems-bobcat-v1",
    "lion":   "systems-lion-v1",
    "tiger":  "systems-tiger-v1",
}
# panel_id -> machine key
PANEL_MACHINE = {
    1: "bobcat", 4: "bobcat", 7: "bobcat", 10: "bobcat",
    2: "lion",   5: "lion",   8: "lion",   11: "lion",
    3: "tiger",  6: "tiger",  9: "tiger",  12: "tiger",
}

for panel in panels:
    machine = PANEL_MACHINE.get(panel["id"])
    if not machine:
        continue
    link = {
        "title": f"{machine.capitalize()} drill-down",
        # By UID so it survives dashboard renames; ${__url_time_range}
        # expands to from=...&to=... preserving the Fleet time range.
        "url": f"/d/{DRILLDOWN_UID[machine]}?${{__url_time_range}}",
        "targetBlank": False,
    }
    panel["fieldConfig"]["defaults"]["links"] = [link]

# Top-of-dashboard nav: a dropdown that auto-lists every dashboard tagged
# "drilldown" (all three machine dashboards). keepTime carries the range.
DASHBOARD_LINKS = [
    {
        "asDropdown": True,
        "icon": "external link",
        "includeVars": False,
        "keepTime": True,
        "tags": ["drilldown"],
        "targetBlank": False,
        "title": "Machine drill-downs",
        "tooltip": "",
        "type": "dashboards",
    }
]


# ---------- Write per-panel JSONs --------------------------------------------

panel_files = [
    "01_bobcat_cpu.panel.json",
    "02_lion_cpu.panel.json",
    "03_tiger_cpu.panel.json",
    "04_bobcat_mem.panel.json",
    "05_lion_mem.panel.json",
    "06_tiger_mem.panel.json",
    "07_bobcat_disks.panel.json",
    "08_lion_disk.panel.json",
    "09_tiger_disk.panel.json",
    "10_bobcat_lastseen.panel.json",
    "11_lion_lastseen.panel.json",
    "12_tiger_lastseen.panel.json",
    "13_fleet_cpu_history.panel.json",
    "14_fleet_net_history.panel.json",
]
panel_paths = []
for fname, panel in zip(panel_files, panels):
    p = BASE / fname
    write_json(p, panel)
    panel_paths.append(p)


# ---------- Dashboard --------------------------------------------------------

dashboard = dashboard_envelope(
    title="Fleet Glance",
    uid="systems-fleet-v1",
    description=(
        "Quick-look across bobcat (Intel Mac), lion (Windows GPU), and "
        "tiger (Synology NAS via SNMP). Machine-column layout, equal "
        "row heights -- bobcat consolidates Root/NVMe/Drobo into a "
        "single bargauge tile so its column matches Lion (single C:) "
        "and Tiger (single Vol 1) on row count. Bottom: CPU history "
        "and Network throughput history time series, full width."
    ),
    tags=["systems", "fleet", "library"],
    panels=panels,
    time_from="now-6h",
    time_to="now",
    refresh="30s",
    links=DASHBOARD_LINKS,
)
dashboard_path = BASE / "fleet_dashboard.json"
write_json(dashboard_path, dashboard)


# ---------- Validation -------------------------------------------------------

flux_paths = sorted(BASE.glob("*.flux"))
ok = run_validation(panel_paths, dashboard_path, flux_paths)
sys.exit(0 if ok else 1)
