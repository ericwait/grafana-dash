#!/usr/bin/env python3
"""
Single source of truth for the lightning panel set.

Reads the 5 .flux files in this directory, builds a .panel.json file for each,
and bundles them into lightning_dashboard.json -- importable via Grafana 12 at
Dashboards -> New -> Import. Every artifact is verified ASCII-only at the end
so a Grafana 12 import never fails on character encoding.

Shares panel factories with the wind and atmospheric build scripts via
grafana_panels.py at the project root.
"""
import sys
from pathlib import Path

# Make the shared helper module importable. This file lives at
# Grafana Data Visualizations/Weather/Lightning/, so the project root is two
# levels up.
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
# Four stat tiles in a row across the top (each 6 wide x 4 tall) over a
# full-width sparkline below.

GRID_DISTANCE  = {"h": 4, "w":  6, "x":  0, "y": 0}
GRID_TIME_SNC  = {"h": 4, "w":  6, "x":  6, "y": 0}
GRID_COUNT_1H  = {"h": 4, "w":  6, "x": 12, "y": 0}
GRID_TREND     = {"h": 4, "w":  6, "x": 18, "y": 0}
GRID_SPARKLINE = {"h": 8, "w": 24, "x":  0, "y": 4}


# ---------- Shared value mappings --------------------------------------------

NO_DATA_MAPPING = [
    {
        "type": "special",
        "options": {
            "match": "null",
            "result": {
                "text": "No recent strike",
                "color": "text",
                "index": 0,
            },
        },
    }
]


# ---------- Panel definitions ------------------------------------------------

panels = [
    # 1) Distance to Last Strike
    stat_panel(
        panel_id=1,
        title="Distance to Last Strike",
        description=(
            "Glanceable safety stat -- miles to the most recent lightning "
            "strike. Red <=6 mi, amber 6-10 mi, green >10 mi. "
            "Source: cobham_ln_lightning_last_distance."
        ),
        flux_text=(BASE / "01_distance_to_last_strike.flux").read_text(),
        unit="lengthmi",
        thresholds_steps=[
            {"color": "red",    "value": None},
            {"color": "orange", "value": 6},
            {"color": "green",  "value": 10},
        ],
        decimals=1,
        gridpos=GRID_DISTANCE,
        mappings=NO_DATA_MAPPING,
    ),

    # 2) Time Since Last Strike
    stat_panel(
        panel_id=2,
        title="Time Since Last Strike",
        description=(
            "Glanceable safety stat -- seconds since the most recent strike "
            "(derived from cobham_ln_lightning_last_distance _time). Red "
            "<10 min, amber 10-30 min, green >=30 min (NOAA all-clear)."
        ),
        flux_text=(BASE / "02_time_since_last_strike.flux").read_text(),
        unit="s",
        thresholds_steps=[
            {"color": "red",    "value": None},
            {"color": "orange", "value": 600},   # 10 minutes
            {"color": "green",  "value": 1800},  # 30 minutes
        ],
        decimals=0,
        gridpos=GRID_TIME_SNC,
        mappings=NO_DATA_MAPPING,
    ),

    # 3) Strikes in Last Hour
    stat_panel(
        panel_id=3,
        title="Strikes Last Hour",
        description=(
            "Glanceable safety stat -- strikes counted in the last 60 min "
            "from cobham_ln_lightning_count_last_1_hr. "
            "Green 0, amber 1-5, red >=6."
        ),
        flux_text=(BASE / "03_strikes_last_hour.flux").read_text(),
        unit="short",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "orange", "value": 1},
            {"color": "red",    "value": 6},
        ],
        decimals=0,
        gridpos=GRID_COUNT_1H,
    ),

    # 4) Lightning Trend
    stat_panel(
        panel_id=4,
        title="Lightning Trend",
        description=(
            "Glanceable trend stat -- pct change in strike rate (last 1hr) "
            "vs the 3hr average rate. Green decaying, yellow steady, orange "
            "25-100 pct intensifying, red >100 pct."
        ),
        flux_text=(BASE / "04_lightning_trend.flux").read_text(),
        unit="percent",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "yellow", "value": 0},
            {"color": "orange", "value": 25},
            {"color": "red",    "value": 100},
        ],
        decimals=0,
        gridpos=GRID_TREND,
    ),

    # 5) Strikes Rolling 1hr (timeseries)
    timeseries_panel(
        panel_id=5,
        title="Strikes (Rolling 1 hr)",
        description=(
            "Time series context for the four lightning stat tiles -- "
            "smoothed cobham_ln_lightning_count_last_1_hr across the "
            "dashboard time range. Thresholds drawn as reference lines."
        ),
        flux_text=(BASE / "05_strikes_sparkline.flux").read_text(),
        unit="short",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "orange", "value": 1},
            {"color": "red",    "value": 6},
        ],
        gridpos=GRID_SPARKLINE,
        fill_opacity=10,
    ),
]


# ---------- Write per-panel JSONs --------------------------------------------

panel_files = [
    "01_distance_to_last_strike.panel.json",
    "02_time_since_last_strike.panel.json",
    "03_strikes_last_hour.panel.json",
    "04_lightning_trend.panel.json",
    "05_strikes_sparkline.panel.json",
]
panel_paths = []
for fname, panel in zip(panel_files, panels):
    p = BASE / fname
    write_json(p, panel)
    panel_paths.append(p)


# ---------- Dashboard --------------------------------------------------------

dashboard = dashboard_envelope(
    title="Lightning Safety",
    uid="lightning-safety-v1",
    description=(
        "Glanceable lightning safety panels backed by Home Assistant Tempest "
        "entities in InfluxDB. Four stat tiles (distance, time-since, count, "
        "trend) over a smoothed sparkline."
    ),
    tags=["weather", "lightning", "library", "glanceable"],
    panels=panels,
    time_from="now-6h",
    time_to="now",
    refresh="30s",
)
dashboard_path = BASE / "lightning_dashboard.json"
write_json(dashboard_path, dashboard)


# ---------- Validation -------------------------------------------------------

flux_paths = sorted(BASE.glob("*.flux"))
ok = run_validation(panel_paths, dashboard_path, flux_paths)
sys.exit(0 if ok else 1)
