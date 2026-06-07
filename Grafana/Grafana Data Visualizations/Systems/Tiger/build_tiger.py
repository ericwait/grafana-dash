#!/usr/bin/env python3
"""
Single source of truth for the Tiger drill-down dashboard (Systems/Tiger/).

Hybrid layout: a shared "core" section (CPU / memory headline stats plus
Synology system temp / status tiles, then CPU and memory history, load
average, volume capacity, per-NIC throughput) followed by a bespoke Synology
section that exploits the SNMP-only telemetry unique to the NAS: per-drive
temperatures (now + history) and a consolidated health-status tile (system
fan / CPU fan / power / RAID).

  Row 1 (y= 0, h=4):  CPU% | Memory% | Sys temp | Sys status  (4 stat tiles)
  Row 2 (y= 4, h=8):  CPU history | Memory history
  Row 3 (y=12, h=8):  Load average | Volume capacity (bargauge)
  Row 4 (y=20, h=8):  Network throughput | Drive temperatures (now, bargauge)
  Row 5 (y=28, h=8):  Drive temperatures history | Health status (multi-tile)

Tiger is scraped via SNMP from bobcat, so several values are computed:
CPU = 100 - usage_idle, memory excludes buffer/cache, volume/disk percentages
are derived from size + free byte counts. See each dd*.flux header.

Uses shared panel factories from grafana_panels.py at the project root.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from grafana_panels import (  # noqa: E402
    stat_panel,
    bargauge_panel,
    timeseries_panel,
    text_panel,
    dashboard_envelope,
    run_validation,
    write_json,
)

BASE = Path(__file__).parent.resolve()


# ---------- Panel grid layout (24-wide) --------------------------------------

GRID_CPU_NOW    = {"h": 4,  "w":  6, "x":  0, "y":  0}
GRID_MEM_NOW    = {"h": 4,  "w":  6, "x":  6, "y":  0}
GRID_STEMP_NOW  = {"h": 4,  "w":  6, "x": 12, "y":  0}
GRID_STAT_NOW   = {"h": 4,  "w":  6, "x": 18, "y":  0}

GRID_CPU_HIST   = {"h": 8,  "w": 12, "x":  0, "y":  4}
GRID_MEM_HIST   = {"h": 8,  "w": 12, "x": 12, "y":  4}

GRID_LOAD       = {"h": 8,  "w": 12, "x":  0, "y": 12}
GRID_VOL_CAP    = {"h": 8,  "w": 12, "x": 12, "y": 12}

GRID_NET_HIST   = {"h": 8,  "w": 12, "x":  0, "y": 20}
GRID_DTEMP_NOW  = {"h": 8,  "w": 12, "x": 12, "y": 20}

GRID_DTEMP_HIST = {"h": 8,  "w": 12, "x":  0, "y": 28}
GRID_HEALTH     = {"h": 8,  "w": 12, "x": 12, "y": 28}


# ---------- Shared threshold presets -----------------------------------------

# CPU on a NAS: anything sustained above ~25% is unusual, so the bands are
# tighter than on the workstations.
CPU_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 25.0},
    {"color": "orange", "value": 50.0},
    {"color": "red",    "value": 80.0},
]
MEM_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 70.0},
    {"color": "orange", "value": 85.0},
    {"color": "red",    "value": 95.0},
]
DISK_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 70.0},
    {"color": "orange", "value": 85.0},
    {"color": "red",    "value": 95.0},
]
# Drive / chassis temperatures (deg C): NAS spinning disks want to stay
# under ~50 C; the array's own warning band typically starts around 60 C.
TEMP_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 45.0},
    {"color": "orange", "value": 55.0},
    {"color": "red",    "value": 65.0},
]
# Load average on an 8-core DS1819+: green up to ~half the cores, red once
# the run queue exceeds core count.
LOAD_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 4.0},
    {"color": "orange", "value": 8.0},
    {"color": "red",    "value": 16.0},
]
# Synology status enums: 1 = Normal (green), anything >= 2 is a problem
# (red). The mapping below turns the raw integers into words.
STATUS_THRESHOLDS = [
    {"color": "green", "value": None},
    {"color": "red",   "value": 1.5},
]
STATUS_MAPPINGS = [
    {
        "type": "value",
        "options": {
            "1":  {"text": "OK",        "index": 0},
            "2":  {"text": "Failed",    "index": 1},
            "11": {"text": "Degraded",  "index": 2},
            "12": {"text": "Crashed",   "index": 3},
        },
    },
]


# ---------- Panel definitions ------------------------------------------------

panels = [
    # Row 1 -- headline stats
    stat_panel(
        panel_id=1,
        title="CPU",
        description=(
            "Current CPU usage % on tiger (Synology DS1819+ via SNMP), "
            "computed 100 - usage_idle. Anything sustained >25% on the NAS "
            "is unusual and worth checking what is running."
        ),
        flux_text=(BASE / "dd01_cpu_now.flux").read_text(),
        unit="percent",
        thresholds_steps=CPU_THRESHOLDS,
        decimals=1,
        gridpos=GRID_CPU_NOW,
    ),
    stat_panel(
        panel_id=2,
        title="Memory",
        description=(
            "Genuine memory usage % (total - available - buffered - cached) "
            "/ total. DSM does aggressive buffer/cache, so this "
            "cache-excluding figure is the meaningful one; 50-70% is normal."
        ),
        flux_text=(BASE / "dd02_mem_now.flux").read_text(),
        unit="percent",
        thresholds_steps=MEM_THRESHOLDS,
        decimals=1,
        gridpos=GRID_MEM_NOW,
    ),
    stat_panel(
        panel_id=3,
        title="System temp",
        description=(
            "Chassis/system temperature in deg C (synoSystemTemperature), "
            "distinct from the per-drive temperatures below."
        ),
        flux_text=(BASE / "dd03_systemp_now.flux").read_text(),
        unit="celsius",
        thresholds_steps=TEMP_THRESHOLDS,
        decimals=0,
        gridpos=GRID_STEMP_NOW,
    ),
    stat_panel(
        panel_id=4,
        title="System status",
        description=(
            "Overall Synology system status (synoSystemStatus): 1 = Normal, "
            "2 = Failed. Mapped to OK / Failed and colored green / red."
        ),
        flux_text=(BASE / "dd04_status_now.flux").read_text(),
        unit="none",
        thresholds_steps=STATUS_THRESHOLDS,
        decimals=0,
        gridpos=GRID_STAT_NOW,
        mappings=STATUS_MAPPINGS,
        text_mode="value",
    ),

    # Row 2 -- CPU and memory history
    timeseries_panel(
        panel_id=5,
        title="CPU history",
        description=(
            "CPU usage % over the time range, computed as 100 - usage_idle "
            "from the SNMP scrape."
        ),
        flux_text=(BASE / "dd05_cpu_history.flux").read_text(),
        unit="percent",
        thresholds_steps=CPU_THRESHOLDS,
        gridpos=GRID_CPU_HIST,
        fill_opacity=10,
        line_width=2,
        legend_visible=True,
        min_value=0,
        max_value=100,
    ),
    timeseries_panel(
        panel_id=6,
        title="Memory history",
        description=(
            "Genuine memory usage % over the time range, using the same "
            "buffer/cache-excluding formula as the headline tile."
        ),
        flux_text=(BASE / "dd06_mem_history.flux").read_text(),
        unit="percent",
        thresholds_steps=MEM_THRESHOLDS,
        gridpos=GRID_MEM_HIST,
        fill_opacity=10,
        line_width=2,
        legend_visible=True,
        min_value=0,
        max_value=100,
    ),

    # Row 3 -- load + volume capacity
    timeseries_panel(
        panel_id=7,
        title="Load average",
        description=(
            "1 / 5 / 15-minute load average. On the 8-core DS1819+, "
            "sustained load above ~8 means the run queue (including disk IO "
            "wait) is saturated -- a better signal than CPU% alone."
        ),
        flux_text=(BASE / "dd07_load_history.flux").read_text(),
        unit="none",
        thresholds_steps=LOAD_THRESHOLDS,
        gridpos=GRID_LOAD,
        fill_opacity=6,
        line_width=2,
        legend_visible=True,
    ),
    bargauge_panel(
        panel_id=8,
        title="Volume capacity",
        description=(
            "Used % per Synology volume from the synology_raid table "
            "(total_size - free_size) / total_size. Volume 1 is the ~60 TB "
            "main array. Using synology_raid avoids the bind-mount and "
            "pseudo-memory rows in the disk table."
        ),
        flux_text=(BASE / "dd08_volume_capacity.flux").read_text(),
        unit="percent",
        thresholds_steps=DISK_THRESHOLDS,
        gridpos=GRID_VOL_CAP,
        decimals=1,
        orientation="horizontal",
        display_mode="lcd",
        min_value=0,
        max_value=100,
    ),

    # Row 4 -- network + drive temps now
    timeseries_panel(
        panel_id=9,
        title="Network throughput by interface",
        description=(
            "rx + tx bytes/sec per physical uplink (eth0-eth4), one line "
            "each. The docker/ovs bridge interfaces in the SNMP IF-MIB are "
            "filtered out. Computed via derivative() over the byte counters."
        ),
        flux_text=(BASE / "dd09_net_history.flux").read_text(),
        unit="Bps",
        thresholds_steps=[{"color": "blue", "value": None}],
        gridpos=GRID_NET_HIST,
        fill_opacity=8,
        line_width=2,
        legend_visible=True,
    ),
    bargauge_panel(
        panel_id=10,
        title="Drive temperatures (now)",
        description=(
            "Current temperature in deg C for each of the 8 bays "
            "(Disk 1..Disk 8). A single hot drive relative to its neighbors "
            "is an early failure / airflow signal. Drives reporting -1 (no "
            "SMART temp) are dropped."
        ),
        flux_text=(BASE / "dd10_drive_temps_now.flux").read_text(),
        unit="celsius",
        thresholds_steps=TEMP_THRESHOLDS,
        gridpos=GRID_DTEMP_NOW,
        decimals=0,
        orientation="horizontal",
        display_mode="lcd",
        min_value=0,
        max_value=70,
    ),

    # Row 5 -- drive temp history + health status (bespoke)
    timeseries_panel(
        panel_id=11,
        title="Drive temperatures history",
        description=(
            "Per-drive temperature in deg C over the time range, one line "
            "per bay. The spread between coolest and hottest drive over time "
            "surfaces a failing drive or a dying chassis fan."
        ),
        flux_text=(BASE / "dd11_drive_temps_history.flux").read_text(),
        unit="celsius",
        thresholds_steps=TEMP_THRESHOLDS,
        gridpos=GRID_DTEMP_HIST,
        fill_opacity=6,
        line_width=2,
        legend_visible=True,
    ),
    stat_panel(
        panel_id=12,
        title="Health status",
        description=(
            "System fan / CPU fan / power-supply / RAID status as four "
            "mini-tiles. Each is a Synology enum: 1 = Normal (OK, green); "
            "fans and power use 2 = Failed; RAID uses 11 = Degraded, 12 = "
            "Crashed (2-10 are in-progress repair/scrub/expand). Anything "
            "above OK is red."
        ),
        flux_text=[
            (BASE / "dd12_status_sysfan.flux").read_text(),
            (BASE / "dd12_status_cpufan.flux").read_text(),
            (BASE / "dd12_status_power.flux").read_text(),
            (BASE / "dd12_status_raid.flux").read_text(),
        ],
        unit="none",
        thresholds_steps=STATUS_THRESHOLDS,
        decimals=0,
        gridpos=GRID_HEALTH,
        mappings=STATUS_MAPPINGS,
        orientation="horizontal",
    ),
]


# ---------- Write per-panel JSONs --------------------------------------------

panel_files = [
    "dd01_cpu_now.panel.json",
    "dd02_mem_now.panel.json",
    "dd03_systemp_now.panel.json",
    "dd04_status_now.panel.json",
    "dd05_cpu_history.panel.json",
    "dd06_mem_history.panel.json",
    "dd07_load_history.panel.json",
    "dd08_volume_capacity.panel.json",
    "dd09_net_history.panel.json",
    "dd10_drive_temps_now.panel.json",
    "dd11_drive_temps_history.panel.json",
    "dd12_health_status.panel.json",
]
panel_paths = []
for fname, panel in zip(panel_files, panels):
    p = BASE / fname
    write_json(p, panel)
    panel_paths.append(p)


# ---------- Title banner -----------------------------------------------------
# A full-width Text panel at the very top names the machine in large type so
# the dashboard is self-identifying in playlist/kiosk mode (where the nav bar
# and dashboard title are hidden). Added AFTER the per-panel JSON write loop
# so it gets no standalone .panel.json; the 12 data panels shift down by the
# banner height to make room.

BANNER_H = 3
for _p in panels:
    _p["gridPos"]["y"] += BANNER_H

banner = text_panel(
    panel_id=100,
    content=(
        "# TIGER\n\n"
        "Synology DS1819+ - 8-bay NAS via SNMP"
    ),
    gridpos={"h": BANNER_H, "w": 24, "x": 0, "y": 0},
)
panels = [banner] + panels


# ---------- Dashboard --------------------------------------------------------

# "Back to Fleet" nav link (top of dashboard) so navigation is bidirectional
# with the Fleet glance. By UID so it survives renames; keepTime carries the
# current time range back.
DASHBOARD_LINKS = [
    {
        "asDropdown": False,
        "icon": "dashboard",
        "includeVars": False,
        "keepTime": True,
        "tags": [],
        "targetBlank": False,
        "title": "Back to Fleet",
        "tooltip": "",
        "type": "link",
        "url": "/d/systems-fleet-v1",
    }
]

dashboard = dashboard_envelope(
    title="Tiger Drill-down",
    uid="systems-tiger-v1",
    description=(
        "Deep inspection of tiger (Synology DS1819+, 8 bays, scraped via "
        "SNMP from bobcat). Core section: CPU / memory stats, system temp "
        "and status, CPU and memory history, load average, volume capacity, "
        "per-NIC throughput. Bespoke Synology section: per-drive "
        "temperatures (now + history) and consolidated fan / power / RAID "
        "health. Several metrics are computed -- see each dd*.flux header."
    ),
    tags=["systems", "tiger", "drilldown"],
    panels=panels,
    time_from="now-6h",
    time_to="now",
    refresh="30s",
    links=DASHBOARD_LINKS,
)
dashboard_path = BASE / "tiger_dashboard.json"
write_json(dashboard_path, dashboard)


# ---------- Validation -------------------------------------------------------

flux_paths = sorted(BASE.glob("dd*.flux"))
ok = run_validation(panel_paths, dashboard_path, flux_paths)
sys.exit(0 if ok else 1)
