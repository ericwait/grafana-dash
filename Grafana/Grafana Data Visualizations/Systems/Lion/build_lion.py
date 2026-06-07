#!/usr/bin/env python3
"""
Single source of truth for the Lion drill-down dashboard (Systems/Lion/).

Hybrid layout: a shared "core" section (CPU / memory headline stats plus
GPU temp / util headline stats, then CPU and memory history, disk capacity
by drive, per-NIC network throughput) followed by a bespoke GPU section that
exploits lion being the only box with an NVIDIA GPU (nvidia_smi):
utilization by engine, temperature + power, VRAM occupancy, and clock domains.

  Row 1 (y= 0, h=4):  CPU% | Memory% | GPU temp | GPU util    (4 stat tiles)
  Row 2 (y= 4, h=8):  CPU breakdown history | Memory & pagefile history
  Row 3 (y=12, h=8):  Disk capacity by drive (bargauge) | Net throughput
  Row 4 (y=20, h=8):  GPU utilization history | GPU temperature & power
  Row 5 (y=28, h=8):  GPU VRAM used % | GPU clocks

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
GRID_GTEMP_NOW  = {"h": 4,  "w":  6, "x": 12, "y":  0}
GRID_GUTIL_NOW  = {"h": 4,  "w":  6, "x": 18, "y":  0}

GRID_CPU_HIST   = {"h": 8,  "w": 12, "x":  0, "y":  4}
GRID_MEM_HIST   = {"h": 8,  "w": 12, "x": 12, "y":  4}

GRID_DISK_CAP   = {"h": 8,  "w":  8, "x":  0, "y": 12}
GRID_NET_HIST   = {"h": 8,  "w": 16, "x":  8, "y": 12}

GRID_GUTIL_HIST = {"h": 8,  "w": 12, "x":  0, "y": 20}
GRID_GTEMP_PWR  = {"h": 8,  "w": 12, "x": 12, "y": 20}

GRID_GVRAM      = {"h": 8,  "w": 12, "x":  0, "y": 28}
GRID_GCLOCKS    = {"h": 8,  "w": 12, "x": 12, "y": 28}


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
# GPU temperature (deg C): RTX 30-series laptop parts throttle around 87 C.
# Bands flag "warming up" / "hot" / "at the throttle limit".
GPU_TEMP_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 70.0},
    {"color": "orange", "value": 80.0},
    {"color": "red",    "value": 87.0},
]
# GPU utilization: high util is the expected state during work, not an
# alarm -- so the bands are informational (idle / light / busy / saturated).
GPU_UTIL_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "blue",   "value": 25.0},
    {"color": "yellow", "value": 75.0},
    {"color": "orange", "value": 95.0},
]


# ---------- Panel definitions ------------------------------------------------

panels = [
    # Row 1 -- headline stats
    stat_panel(
        panel_id=1,
        title="CPU",
        description=(
            "Current cpu-total usage_active on lion (Alienware x17 R1, "
            "Windows 11). Steady highs are normal during ML inference or "
            "Steam; sustained spikes warrant a thermal look."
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
            "Current mem used_percent on Windows (includes file cache). ML "
            "inference can spike this fast; sustained >85% warrants checking "
            "which model is loaded."
        ),
        flux_text=(BASE / "dd02_mem_now.flux").read_text(),
        unit="percent",
        thresholds_steps=MEM_THRESHOLDS,
        decimals=1,
        gridpos=GRID_MEM_NOW,
    ),
    stat_panel(
        panel_id=3,
        title="GPU temp",
        description=(
            "Current GPU die temperature (RTX 3080 Laptop, nvidia_smi). The "
            "30-series laptop parts throttle around 87 C; a sustained climb "
            "toward that is the headline thermal signal."
        ),
        flux_text=(BASE / "dd03_gpu_temp_now.flux").read_text(),
        unit="celsius",
        thresholds_steps=GPU_TEMP_THRESHOLDS,
        decimals=0,
        gridpos=GRID_GTEMP_NOW,
    ),
    stat_panel(
        panel_id=4,
        title="GPU util",
        description=(
            "Current GPU compute utilization % (nvidia_smi utilization_gpu) "
            "-- the SM/compute busy fraction, the single best is-the-GPU-"
            "working glance."
        ),
        flux_text=(BASE / "dd04_gpu_util_now.flux").read_text(),
        unit="percent",
        thresholds_steps=GPU_UTIL_THRESHOLDS,
        decimals=0,
        gridpos=GRID_GUTIL_NOW,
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
        title="Memory & pagefile history",
        description=(
            "RAM used % and pagefile used % on one axis. Watch whether the "
            "pagefile climbs alongside RAM -- that is the genuine memory-"
            "pressure signal on Windows."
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
        title="Disk capacity by drive",
        description=(
            "Current used % for each fixed drive on lion. Telegraf tags the "
            "mount as \"\\C:\" / \"\\D:\"; one bar per drive, labeled by "
            "path."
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
            "rx + tx bytes/sec per interface (lion has a single Ethernet "
            "NIC). Computed via derivative() over the cumulative byte "
            "counters."
        ),
        flux_text=(BASE / "dd08_net_history.flux").read_text(),
        unit="Bps",
        thresholds_steps=[{"color": "blue", "value": None}],
        gridpos=GRID_NET_HIST,
        fill_opacity=8,
        line_width=2,
        legend_visible=True,
    ),

    # Row 4 -- GPU utilization + temp/power (bespoke)
    timeseries_panel(
        panel_id=9,
        title="GPU utilization history",
        description=(
            "GPU engine utilization % over time: compute, memory controller, "
            "encoder, decoder. Shows whether a workload is compute-bound, "
            "memory-bound, or doing media transcode."
        ),
        flux_text=(BASE / "dd09_gpu_util_history.flux").read_text(),
        unit="percent",
        thresholds_steps=GPU_UTIL_THRESHOLDS,
        gridpos=GRID_GUTIL_HIST,
        fill_opacity=8,
        line_width=2,
        legend_visible=True,
    ),
    timeseries_panel(
        panel_id=10,
        title="GPU temperature & power",
        description=(
            "GPU die temperature (deg C, left axis) and board power draw (W, "
            "right axis). They move as a pair under load; power on a second "
            "axis keeps both readable on one panel."
        ),
        flux_text=(BASE / "dd10_gpu_temp_power.flux").read_text(),
        unit="celsius",
        thresholds_steps=GPU_TEMP_THRESHOLDS,
        gridpos=GRID_GTEMP_PWR,
        fill_opacity=6,
        line_width=2,
        legend_visible=True,
        # Put "GPU power" on a second Y axis in watts; leave temperature on
        # the default left (celsius) axis.
        field_overrides=[
            {
                "matcher": {"id": "byName", "options": "GPU power"},
                "properties": [
                    {"id": "unit", "value": "watt"},
                    {"id": "custom.axisPlacement", "value": "right"},
                    {"id": "custom.axisLabel", "value": "Power (W)"},
                ],
            },
            {
                "matcher": {"id": "byName", "options": "GPU temp"},
                "properties": [
                    {"id": "custom.axisLabel", "value": "Temp (C)"},
                ],
            },
        ],
    ),

    # Row 5 -- GPU VRAM + clocks (bespoke)
    timeseries_panel(
        panel_id=11,
        title="GPU VRAM used %",
        description=(
            "VRAM occupancy as a percent of the 16384 MiB total, computed "
            "as (total - free) / total because the driver memory_used field "
            "is unreliable. Watch against the ceiling when loading models."
        ),
        flux_text=(BASE / "dd11_gpu_mem.flux").read_text(),
        unit="percent",
        thresholds_steps=MEM_THRESHOLDS,
        gridpos=GRID_GVRAM,
        fill_opacity=10,
        line_width=2,
        legend_visible=True,
    ),
    timeseries_panel(
        panel_id=12,
        title="GPU clocks (MHz)",
        description=(
            "GPU clock domains in MHz: graphics, SM, memory. Clocks dropping "
            "under sustained load while temperature is high is the signature "
            "of thermal throttling. Unit left unset so the raw MHz values "
            "show without SI rescaling."
        ),
        flux_text=(BASE / "dd12_gpu_clocks.flux").read_text(),
        unit="none",
        thresholds_steps=[{"color": "blue", "value": None}],
        gridpos=GRID_GCLOCKS,
        fill_opacity=6,
        line_width=2,
        legend_visible=True,
    ),
]


# ---------- Write per-panel JSONs --------------------------------------------

panel_files = [
    "dd01_cpu_now.panel.json",
    "dd02_mem_now.panel.json",
    "dd03_gpu_temp_now.panel.json",
    "dd04_gpu_util_now.panel.json",
    "dd05_cpu_history.panel.json",
    "dd06_mem_history.panel.json",
    "dd07_disk_capacity.panel.json",
    "dd08_net_history.panel.json",
    "dd09_gpu_util_history.panel.json",
    "dd10_gpu_temp_power.panel.json",
    "dd11_gpu_mem.panel.json",
    "dd12_gpu_clocks.panel.json",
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
        "# LION\n\n"
        "Alienware x17 R1 - Windows 11 - RTX 3080 Laptop GPU"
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
    title="Lion Drill-down",
    uid="systems-lion-v1",
    description=(
        "Deep inspection of lion (Alienware x17 R1, Windows 11, RTX 3080 "
        "Laptop GPU). Core section: CPU / memory stats, CPU and memory "
        "history, disk capacity by drive, per-NIC throughput. Bespoke GPU "
        "section: utilization by engine, temperature + power, VRAM "
        "occupancy, and clock domains."
    ),
    tags=["systems", "lion", "drilldown"],
    panels=panels,
    time_from="now-6h",
    time_to="now",
    refresh="30s",
    links=DASHBOARD_LINKS,
)
dashboard_path = BASE / "lion_dashboard.json"
write_json(dashboard_path, dashboard)


# ---------- Validation -------------------------------------------------------

flux_paths = sorted(BASE.glob("dd*.flux"))
ok = run_validation(panel_paths, dashboard_path, flux_paths)
sys.exit(0 if ok else 1)
