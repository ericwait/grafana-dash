#!/usr/bin/env python3
"""
Single source of truth for the Atmospheric Conditions dashboard
(pressure + precipitation, 8 panels).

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
# Row 1 (y=0): pressure stats -- 2 panels, 12 wide each.
# Row 2 (y=4): precipitation stats -- 4 panels, 6 wide each.
# Row 3 (y=8): timeseries -- 2 panels, 12 wide each, 8 tall.

GRID_PRESS_CUR  = {"h": 4, "w": 12, "x":  0, "y": 0}
GRID_PRESS_3H   = {"h": 4, "w": 12, "x": 12, "y": 0}
GRID_PRECIP_INT = {"h": 4, "w":  6, "x":  0, "y": 4}
GRID_PRECIP_TDY = {"h": 4, "w":  6, "x":  6, "y": 4}
GRID_PRECIP_YST = {"h": 4, "w":  6, "x": 12, "y": 4}
GRID_PRECIP_DUR = {"h": 4, "w":  6, "x": 18, "y": 4}
GRID_PRESS_HIST = {"h": 8, "w": 12, "x":  0, "y": 8}
GRID_PRECIP_HST = {"h": 8, "w": 12, "x": 12, "y": 8}


# ---------- Shared threshold preset ------------------------------------------

# Neutral single-color thresholds for stats where another panel does the
# alerting (current pressure -- the 3h trend panel handles alerts).
NEUTRAL_BLUE = [{"color": "blue", "value": None}]

# Precipitation severity preset reused across today/yesterday totals.
PRECIP_TOTAL_THRESHOLDS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 0.1},
    {"color": "orange", "value": 0.5},
    {"color": "red",    "value": 1.0},
]


# ---------- Panel definitions ------------------------------------------------

panels = [
    # 1) Current Pressure
    stat_panel(
        panel_id=1,
        title="Current Pressure",
        description=(
            "Glanceable spot value -- current local barometric pressure in "
            "inHg from tempest_air_pressure. Neutral color; the action is "
            "in the 3h trend panel."
        ),
        flux_text=(BASE / "01_pressure_current.flux").read_text(),
        unit="inhg",
        thresholds_steps=NEUTRAL_BLUE,
        decimals=2,
        gridpos=GRID_PRESS_CUR,
        color_mode="value",  # text-only color, no full background
    ),

    # 2) 3-Hour Trend
    stat_panel(
        panel_id=2,
        title="3h Pressure Trend",
        description=(
            "Storm-watch stat -- change in pressure over the last 3 hours "
            "via Flux reduce. Rapid fall = storm imminent."
        ),
        flux_text=(BASE / "02_pressure_trend_3h.flux").read_text(),
        unit="inhg",
        thresholds_steps=[
            {"color": "red",    "value": None},
            {"color": "orange", "value": -0.15},
            {"color": "yellow", "value": -0.09},
            {"color": "green",  "value": -0.03},
        ],
        decimals=3,
        gridpos=GRID_PRESS_3H,
    ),

    # 3) Pressure History (timeseries)
    timeseries_panel(
        panel_id=3,
        title="Pressure History",
        description=(
            "Smoothed barometric pressure across the dashboard time range. "
            "Pairs with the precipitation history below for the storm-watch "
            "narrative."
        ),
        flux_text=(BASE / "03_pressure_history.flux").read_text(),
        unit="inhg",
        thresholds_steps=[{"color": "blue", "value": None}],
        gridpos=GRID_PRESS_HIST,
        fill_opacity=4,
    ),

    # 4) Current Precipitation Intensity
    stat_panel(
        panel_id=4,
        title="Rain Intensity",
        description=(
            "Glanceable -- current precipitation intensity in in/h from "
            "tempest_precipitation_intensity. Direct answer to the "
            "is-it-raining-and-how-hard question."
        ),
        flux_text=(BASE / "04_precip_intensity.flux").read_text(),
        unit="short",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "yellow", "value": 0.01},
            {"color": "orange", "value": 0.1},
            {"color": "red",    "value": 0.4},
        ],
        decimals=2,
        gridpos=GRID_PRECIP_INT,
    ),

    # 5) Today's Precipitation
    stat_panel(
        panel_id=5,
        title="Rain Today",
        description=(
            "Total precipitation since midnight today, converted from mm to "
            "inches inside the Flux query."
        ),
        flux_text=(BASE / "05_precip_today.flux").read_text(),
        unit="lengthin",
        thresholds_steps=PRECIP_TOTAL_THRESHOLDS,
        decimals=2,
        gridpos=GRID_PRECIP_TDY,
    ),

    # 6) Yesterday's Precipitation
    stat_panel(
        panel_id=6,
        title="Rain Yesterday",
        description=(
            "Yesterdays precipitation total in inches (converted from mm in "
            "Flux), for day-over-day comparison."
        ),
        flux_text=(BASE / "06_precip_yesterday.flux").read_text(),
        unit="lengthin",
        thresholds_steps=PRECIP_TOTAL_THRESHOLDS,
        decimals=2,
        gridpos=GRID_PRECIP_YST,
    ),

    # 7) Rain Duration Today
    stat_panel(
        panel_id=7,
        title="Rain Duration",
        description=(
            "Minutes of rain today, converted to seconds in Flux so Grafanas "
            "duration unit auto-formats to Xh Ym."
        ),
        flux_text=(BASE / "07_precip_duration_today.flux").read_text(),
        unit="s",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "yellow", "value": 1800},   # 30 min
            {"color": "orange", "value": 7200},   # 2 hours
            {"color": "red",    "value": 21600},  # 6 hours
        ],
        decimals=0,
        gridpos=GRID_PRECIP_DUR,
    ),

    # 8) Precipitation Intensity History (timeseries)
    timeseries_panel(
        panel_id=8,
        title="Rain Intensity History",
        description=(
            "Smoothed precipitation intensity across the dashboard time "
            "range. Threshold lines at 0.1 and 0.4 in/h."
        ),
        flux_text=(BASE / "08_precip_intensity_history.flux").read_text(),
        unit="short",
        thresholds_steps=[
            {"color": "blue",   "value": None},
            {"color": "yellow", "value": 0.1},
            {"color": "red",    "value": 0.4},
        ],
        gridpos=GRID_PRECIP_HST,
        fill_opacity=20,
    ),
]


# ---------- Write per-panel JSONs --------------------------------------------

panel_files = [
    "01_pressure_current.panel.json",
    "02_pressure_trend_3h.panel.json",
    "03_pressure_history.panel.json",
    "04_precip_intensity.panel.json",
    "05_precip_today.panel.json",
    "06_precip_yesterday.panel.json",
    "07_precip_duration_today.panel.json",
    "08_precip_intensity_history.panel.json",
]
panel_paths = []
for fname, panel in zip(panel_files, panels):
    p = BASE / fname
    write_json(p, panel)
    panel_paths.append(p)


# ---------- Dashboard --------------------------------------------------------

dashboard = dashboard_envelope(
    title="Atmospheric Conditions",
    uid="atmospheric-v1",
    description=(
        "Combined pressure and precipitation glanceable panels. Top row: "
        "current pressure + 3h trend. Middle row: rain intensity, today "
        "total, yesterday total, duration. Bottom row: pressure and "
        "intensity history timeseries."
    ),
    tags=["weather", "pressure", "precipitation", "library", "atmospheric"],
    panels=panels,
    time_from="now-24h",
    time_to="now",
    refresh="1m",
)
dashboard_path = BASE / "atmospheric_dashboard.json"
write_json(dashboard_path, dashboard)


# ---------- Validation -------------------------------------------------------

flux_paths = sorted(BASE.glob("*.flux"))
ok = run_validation(panel_paths, dashboard_path, flux_paths)
sys.exit(0 if ok else 1)
