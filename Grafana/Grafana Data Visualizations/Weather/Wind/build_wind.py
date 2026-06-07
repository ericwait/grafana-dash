#!/usr/bin/env python3
"""
Single source of truth for the wind panel set.

Uses shared panel factories from grafana_panels.py at the project root.
The windrose factory below is wind-specific (Operato Windrose plugin) and
stays local. Builds 5 .panel.json files and wind_dashboard.json.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from grafana_panels import (  # noqa: E402
    DS_REF,
    PLUGIN_VERSION,
    stat_panel,
    timeseries_panel,
    dashboard_envelope,
    run_validation,
    write_json,
)

BASE = Path(__file__).parent.resolve()


# ---------- Wind-specific factory --------------------------------------------

def windrose_panel(*, panel_id, title, description, flux_text, gridpos=None):
    """Operato Windrose v1.2.0 panel.

    Option keys verified from a live panel JSON. speedField/directionField
    must point at the Flux column renames (wind_speed / wind_direction --
    the plugin treats these as canonical; other names render NaN%).
    speedBucketsSizeAuto=False enables the explicit speedBuckets array;
    windSpeedUnit=mph matches the project unit convention.
    """
    return {
        "datasource": DS_REF,
        "description": description,
        "fieldConfig": {"defaults": {}, "overrides": []},
        "gridPos": gridpos,
        "id": panel_id,
        "options": {
            # Field bindings -- must match the Flux rename targets.
            "speedField": "wind_speed",
            "directionField": "wind_direction",

            # Speed bucket configuration.
            "speedBuckets": [5, 10, 20, 30],
            "speedBucketsSizeAuto": False,
            "speedBucketsCount": 5,
            "speedBucketsSize": 5,

            # Direction binning.
            "petalsPer90Deg": 3,             # 12 petals total (30 deg each)
            "directionBucketCount": 12,

            # Display unit -- mph matches the rest of the wind dashboard.
            "windSpeedUnit": "mph",

            # Cosmetics.
            "colorPalette": "redscale",
            "tooltipDecimalPlaces": 1,
            "windroseLabels": "compass",
            "cardinalLabels": "cardinal",

            # Legend.
            "showLegend": True,
            "doesLegendOverlay": False,
            "legendPosition": "right",
            "legendAnchor": "bottom",
        },
        "pluginVersion": PLUGIN_VERSION,
        "targets": [{"datasource": DS_REF, "query": flux_text, "refId": "A"}],
        "title": title,
        "type": "operato-windrose-panel",
    }


# ---------- Panel grid layout (24-wide) --------------------------------------
# Row 1: 3 stat tiles (8 wide each). Row 2: windrose (12) + speed envelope
# (12), each 12 tall so the rose has room to breathe.

GRID_SPEED    = {"h": 4,  "w":  8, "x":  0, "y": 0}
GRID_GUST     = {"h": 4,  "w":  8, "x":  8, "y": 0}
GRID_SPREAD   = {"h": 4,  "w":  8, "x": 16, "y": 0}
GRID_ROSE     = {"h": 12, "w": 12, "x":  0, "y": 4}
GRID_ENVELOPE = {"h": 12, "w": 12, "x": 12, "y": 4}


# ---------- Wind envelope field overrides ------------------------------------
# Gust and Lull lines are drawn dashed so they read as "ceiling" and "floor"
# of the speed envelope rather than peer series.

ENVELOPE_OVERRIDES = [
    {
        "matcher": {"id": "byName", "options": "Gust"},
        "properties": [
            {"id": "custom.lineStyle", "value": {"fill": "dash", "dash": [10, 10]}},
            {"id": "custom.lineWidth", "value": 1},
            {"id": "custom.fillOpacity", "value": 0},
        ],
    },
    {
        "matcher": {"id": "byName", "options": "Lull"},
        "properties": [
            {"id": "custom.lineStyle", "value": {"fill": "dash", "dash": [10, 10]}},
            {"id": "custom.lineWidth", "value": 1},
            {"id": "custom.fillOpacity", "value": 0},
        ],
    },
]


# ---------- Panel definitions ------------------------------------------------

panels = [
    stat_panel(
        panel_id=1,
        title="Wind Speed",
        description=(
            "Glanceable -- 1-min averaged wind speed from "
            "tempest_wind_speed_average. Green <10 mph, yellow 10-20, "
            "orange 20-30, red >30."
        ),
        flux_text=(BASE / "01_wind_speed.flux").read_text(),
        unit="velocitymph",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "yellow", "value": 10},
            {"color": "orange", "value": 20},
            {"color": "red",    "value": 30},
        ],
        decimals=1,
        gridpos=GRID_SPEED,
    ),
    stat_panel(
        panel_id=2,
        title="Wind Gust",
        description=(
            "Glanceable -- 1-min max gust from tempest_wind_gust. Thresholds "
            "shifted higher than the speed tile because gusts naturally "
            "exceed the mean. Red at >40 mph = damaging."
        ),
        flux_text=(BASE / "02_wind_gust.flux").read_text(),
        unit="velocitymph",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "yellow", "value": 15},
            {"color": "orange", "value": 25},
            {"color": "red",    "value": 40},
        ],
        decimals=1,
        gridpos=GRID_GUST,
    ),
    stat_panel(
        panel_id=3,
        title="Gust Spread",
        description=(
            "Glanceable -- gust minus lull over the last minute. Indicates "
            "turbulence: low = steady wind, high = unpredictable gusts."
        ),
        flux_text=(BASE / "03_gust_spread.flux").read_text(),
        unit="velocitymph",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "yellow", "value": 5},
            {"color": "orange", "value": 10},
            {"color": "red",    "value": 20},
        ],
        decimals=1,
        gridpos=GRID_SPREAD,
    ),
    windrose_panel(
        panel_id=4,
        title="Wind Rose",
        description=(
            "Polar histogram of wind direction frequency binned by speed. "
            "Honors the dashboard time picker so the same panel serves "
            "short-range current-direction views and long-range prevailing-"
            "wind views. Uses the Operato Windrose plugin."
        ),
        flux_text=(BASE / "04_wind_rose.flux").read_text(),
        gridpos=GRID_ROSE,
    ),
    timeseries_panel(
        panel_id=5,
        title="Wind Envelope",
        description=(
            "Wind speed plus gust ceiling and lull floor over the dashboard "
            "time range. Distance between gust and lull reads as turbulence. "
            "Threshold lines drawn at 10/20/30 mph."
        ),
        flux_text=(BASE / "05_speed_envelope.flux").read_text(),
        unit="velocitymph",
        thresholds_steps=[
            {"color": "green",  "value": None},
            {"color": "yellow", "value": 10},
            {"color": "orange", "value": 20},
            {"color": "red",    "value": 30},
        ],
        gridpos=GRID_ENVELOPE,
        fill_opacity=8,
        field_overrides=ENVELOPE_OVERRIDES,
        tooltip_mode="multi",
    ),
]


# ---------- Write per-panel JSONs --------------------------------------------

panel_files = [
    "01_wind_speed.panel.json",
    "02_wind_gust.panel.json",
    "03_gust_spread.panel.json",
    "04_wind_rose.panel.json",
    "05_speed_envelope.panel.json",
]
panel_paths = []
for fname, panel in zip(panel_files, panels):
    p = BASE / fname
    write_json(p, panel)
    panel_paths.append(p)


# ---------- Dashboard --------------------------------------------------------

dashboard = dashboard_envelope(
    title="Wind",
    uid="wind-glanceable-v1",
    description=(
        "Glanceable wind panels backed by Home Assistant Tempest entities in "
        "InfluxDB. Three stat tiles (speed, gust, spread) over a wind rose "
        "and a speed envelope timeseries."
    ),
    tags=["weather", "wind", "library", "glanceable"],
    panels=panels,
    time_from="now-1h",
    time_to="now",
    refresh="10s",
)
dashboard_path = BASE / "wind_dashboard.json"
write_json(dashboard_path, dashboard)


# ---------- Validation -------------------------------------------------------

flux_paths = sorted(BASE.glob("*.flux"))
ok = run_validation(panel_paths, dashboard_path, flux_paths)
sys.exit(0 if ok else 1)
