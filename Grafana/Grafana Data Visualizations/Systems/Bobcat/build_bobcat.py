#!/usr/bin/env python3
"""
Single source of truth for the Bobcat drill-down dashboard (Systems/Bobcat/).

Hybrid layout: a shared "core" section (CPU / memory / swap / ping headline
stats, then CPU and memory history, disk capacity by mount, per-NIC network
throughput) followed by a bespoke section that exploits bobcat's role as the
Docker host + the only box with local SMART and Apple SMC sensors:
per-container CPU and memory, SMART drive temperatures, and SMC temperatures.

  Row 1 (y= 0, h=4):  CPU% | Memory% | Swap% | Ping ms        (4 stat tiles)
  Row 2 (y= 4, h=8):  CPU breakdown history | Memory & swap history
  Row 3 (y=12, h=8):  Disk capacity by mount (bargauge) | Net throughput
  Row 4 (y=20, h=8):  Docker container CPU | Docker container memory
  Row 5 (y=28, h=8):  SMART drive temps | SMC sensor temps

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

GRID_CPU_NOW   = {"h": 4,  "w":  6, "x":  0, "y":  0}
GRID_MEM_NOW   = {"h": 4,  "w":  6, "x":  6, "y":  0}
GRID_SWAP_NOW  = {"h": 4,  "w":  6, "x": 12, "y":  0}
GRID_PING_NOW  = {"h": 4,  "w":  6, "x": 18, "y":  0}

GRID_CPU_HIST  = {"h": 8,  "w": 12, "x":  0, "y":  4}
GRID_MEM_HIST  = {"h": 8,  "w": 12, "x": 12, "y":  4}

GRID_DISK_CAP  = {"h": 8,  "w":  8, "x":  0, "y": 12}
GRID_NET_HIST  = {"h": 8,  "w": 16, "x":  8, "y": 12}

GRID_DOCK_CPU  = {"h": 8,  "w": 12, "x":  0, "y": 20}
GRID_DOCK_MEM  = {"h": 8,  "w": 12, "x": 12, "y": 20}

GRID_SMART_T   = {"h": 8,  "w": 12, "x":  0, "y": 28}
GRID_SMC_T     = {"h": 8,  "w": 12, "x": 12, "y": 28}


# ---------- Shared threshold presets -----------------------------------------

CPU_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 50.0},
    {"color": "orange", "value": 75.0},
    {"color": "red",    "value": 90.0},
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
# Swap: any sustained swap activity on a workstation is worth noticing, so the
# bands are tight relative to RAM%. >50% used means the box is thrashing.
SWAP_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 5.0},
    {"color": "orange", "value": 25.0},
    {"color": "red",    "value": 50.0},
]
# Ping RTT to 8.8.8.8 over a 10 Gbit NIC: single-digit ms is healthy, tens of
# ms is a busy/contended uplink, >100 ms or null is real trouble.
PING_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 20.0},
    {"color": "orange", "value": 50.0},
    {"color": "red",    "value": 100.0},
]
# Drive temperatures (deg C): SSDs/NVMe throttle around 70 C; spinning disks
# want to stay under ~50 C for longevity. Single shared scale.
TEMP_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 50.0},
    {"color": "orange", "value": 65.0},
    {"color": "red",    "value": 80.0},
]


# ---------- Panel definitions ------------------------------------------------

panels = [
    # Row 1 -- headline stats
    stat_panel(
        panel_id=1,
        title="CPU",
        description=(
            "Current cpu-total usage_active on bobcat (Intel Mac, Docker + "
            "InfluxDB + Grafana + HAOS host). Sustained >75% usually means "
            "Immich AI indexing or the HAOS VM is hot."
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
            "Current mem used_percent on macOS. File cache counts as used, "
            "so high values are normal; the swap tile to the right is the "
            "real pressure signal."
        ),
        flux_text=(BASE / "dd02_mem_now.flux").read_text(),
        unit="percent",
        thresholds_steps=MEM_THRESHOLDS,
        decimals=1,
        gridpos=GRID_MEM_NOW,
    ),
    stat_panel(
        panel_id=3,
        title="Swap",
        description=(
            "Current swap used_percent. Unlike file-cache-inflated RAM%, "
            "active swap means the working set exceeds physical RAM -- "
            "anything sustained above a few percent is genuine pressure."
        ),
        flux_text=(BASE / "dd03_swap_now.flux").read_text(),
        unit="percent",
        thresholds_steps=SWAP_THRESHOLDS,
        decimals=1,
        gridpos=GRID_SWAP_NOW,
    ),
    stat_panel(
        panel_id=4,
        title="Ping 8.8.8.8",
        description=(
            "Current ICMP round-trip latency from the 10 Gbit NIC to Google "
            "DNS (inputs.ping, count=1). A spike or null flags upstream "
            "connectivity trouble distinct from a busy host."
        ),
        flux_text=(BASE / "dd04_ping_now.flux").read_text(),
        unit="ms",
        thresholds_steps=PING_THRESHOLDS,
        decimals=1,
        gridpos=GRID_PING_NOW,
    ),

    # Row 2 -- CPU and memory history
    timeseries_panel(
        panel_id=5,
        title="CPU breakdown history",
        description=(
            "cpu-total usage split into User / System / Idle over the time "
            "range, so a busy box reads as userland-hot vs kernel/IO-hot."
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
        title="Memory & swap history",
        description=(
            "RAM used % and swap used % on one axis. Watch whether swap "
            "climbs alongside RAM -- that is the genuine memory-pressure "
            "signal on macOS."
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

    # Row 3 -- disk capacity + network
    bargauge_panel(
        panel_id=7,
        title="Disk capacity by mount",
        description=(
            "Current used % for every mounted volume on bobcat (/, "
            "/Volumes/nvmeStick, /Volumes/Drobo, ...). One bar per mount, "
            "labeled by path; new mounts appear automatically."
        ),
        flux_text=(BASE / "dd07_disk_capacity.flux").read_text(),
        unit="percent",
        thresholds_steps=DISK_THRESHOLDS,
        gridpos=GRID_DISK_CAP,
        decimals=1,
        orientation="horizontal",
        display_mode="lcd",
        min_value=0,
        max_value=100,
    ),
    timeseries_panel(
        panel_id=8,
        title="Network throughput by interface",
        description=(
            "rx + tx bytes/sec per physical interface (en*), one line each, "
            "so the 10 Gbit NIC is separable from the others. Computed via "
            "derivative() over the cumulative byte counters."
        ),
        flux_text=(BASE / "dd08_net_history.flux").read_text(),
        unit="Bps",
        thresholds_steps=[{"color": "blue", "value": None}],
        gridpos=GRID_NET_HIST,
        fill_opacity=8,
        line_width=2,
        legend_visible=True,
    ),

    # Row 4 -- Docker containers (bespoke)
    timeseries_panel(
        panel_id=9,
        title="Docker container CPU %",
        description=(
            "Per-container usage_percent over time, one line per container "
            "(InfluxDB, Grafana, Immich, ...). Docker-native normalized "
            "figure, already scaled across host cores."
        ),
        flux_text=(BASE / "dd09_docker_cpu.flux").read_text(),
        unit="percent",
        thresholds_steps=CPU_THRESHOLDS,
        gridpos=GRID_DOCK_CPU,
        fill_opacity=8,
        line_width=2,
        legend_visible=True,
    ),
    timeseries_panel(
        panel_id=10,
        title="Docker container memory",
        description=(
            "Per-container resident memory in bytes over time, one line per "
            "container. Absolute bytes (not %) because container limits "
            "differ and many are unlimited."
        ),
        flux_text=(BASE / "dd10_docker_mem.flux").read_text(),
        unit="bytes",
        thresholds_steps=[{"color": "blue", "value": None}],
        gridpos=GRID_DOCK_MEM,
        fill_opacity=8,
        line_width=2,
        legend_visible=True,
    ),

    # Row 5 -- drive + chassis temperatures (bespoke)
    timeseries_panel(
        panel_id=11,
        title="SMART drive temperatures",
        description=(
            "Per-drive temperature in deg C (inputs.smart), one line per "
            "device. Climbing temps under sustained IO are an early warning "
            "well before SMART throws an error."
        ),
        flux_text=(BASE / "dd11_smart_temps.flux").read_text(),
        unit="celsius",
        thresholds_steps=TEMP_THRESHOLDS,
        gridpos=GRID_SMART_T,
        fill_opacity=8,
        line_width=2,
        legend_visible=True,
    ),
    timeseries_panel(
        panel_id=12,
        title="CPU & battery temperature (SMC)",
        description=(
            "On-die CPU and battery temperatures from the Apple SMC via the "
            "mac_temps.sh / iStats helper. The helper also publishes ~43 raw "
            "4-char SMC keys (TC0P, TG0P, ...); those are cryptic and "
            "model-specific, so only the named sensors (cpu, battery) are "
            "plotted. Edit the sensor filter in dd12 to inspect a raw key."
        ),
        flux_text=(BASE / "dd12_smc_temps.flux").read_text(),
        unit="celsius",
        thresholds_steps=TEMP_THRESHOLDS,
        gridpos=GRID_SMC_T,
        fill_opacity=8,
        line_width=2,
        legend_visible=True,
    ),
]


# ---------- Write per-panel JSONs --------------------------------------------

panel_files = [
    "dd01_cpu_now.panel.json",
    "dd02_mem_now.panel.json",
    "dd03_swap_now.panel.json",
    "dd04_ping_now.panel.json",
    "dd05_cpu_history.panel.json",
    "dd06_mem_history.panel.json",
    "dd07_disk_capacity.panel.json",
    "dd08_net_history.panel.json",
    "dd09_docker_cpu.panel.json",
    "dd10_docker_mem.panel.json",
    "dd11_smart_temps.panel.json",
    "dd12_smc_temps.panel.json",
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
        "# BOBCAT\n\n"
        "Intel MacBook - Docker / InfluxDB / Grafana / HAOS host"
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
    title="Bobcat Drill-down",
    uid="systems-bobcat-v1",
    description=(
        "Deep inspection of bobcat (Intel MacBook, Docker + InfluxDB + "
        "Grafana + HAOS host). Core section: CPU / memory / swap / ping "
        "stats, CPU and memory history, disk capacity by mount, per-NIC "
        "throughput. Bespoke section: per-container CPU and memory, SMART "
        "drive temperatures, and Apple SMC sensor temperatures."
    ),
    tags=["systems", "bobcat", "drilldown"],
    panels=panels,
    time_from="now-6h",
    time_to="now",
    refresh="30s",
    links=DASHBOARD_LINKS,
)
dashboard_path = BASE / "bobcat_dashboard.json"
write_json(dashboard_path, dashboard)


# ---------- Validation -------------------------------------------------------

flux_paths = sorted(BASE.glob("dd*.flux"))
ok = run_validation(panel_paths, dashboard_path, flux_paths)
sys.exit(0 if ok else 1)
