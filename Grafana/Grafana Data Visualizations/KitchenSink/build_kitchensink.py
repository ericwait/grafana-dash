#!/usr/bin/env python3
"""
Single source of truth for the Kitchen Sink dashboard (KitchenSink/).

One screen, no scrolling, information-dense -- weather on the left, the
bobcat/lion/tiger fleet on the right, designed for an always-on 4K wallboard.
Reuses the proven Flux queries from the Weather/ and Systems/ dashboards
(verified row-for-row against the live InfluxDB) so this dashboard stays in
lockstep with the per-domain dashboards it summarizes.

Layout (24-wide grid, total height 32 rows):

  y= 0 h=2  Banner (full width)
  y= 2 h=4  NOW row A:  Temp Feels Wind Gust | BobCPU LionCPU TigerCPU GPUtemp
  y= 6 h=4  NOW row B:  Press Trend RainTdy RainInt | BobMem LionMem TigMem GPUutil
  y=10 h=8  HISTORY:    Temp hist | Wind hist | Fleet CPU hist | Fleet Net hist
  y=18 h=9  DEEP:       Indoor temps | Lion GPU engines | Tiger drive temps
  y=27 h=5  STRIP:      Indoor humidity | Disk capacity | Bobcat temps | Last seen

Uses shared panel factories from grafana_panels.py at the project root.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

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


def flux(name: str) -> str:
    return (BASE / name).read_text()


# ---------- Threshold presets ------------------------------------------------

TEMP_F = [
    {"color": "blue",   "value": None},
    {"color": "green",  "value": 45.0},
    {"color": "yellow", "value": 80.0},
    {"color": "orange", "value": 90.0},
    {"color": "red",    "value": 100.0},
]
WIND = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 10.0},
    {"color": "orange", "value": 20.0},
    {"color": "red",    "value": 30.0},
]
PRESS_NEUTRAL = [{"color": "blue", "value": None}]
TREND = [
    {"color": "red",    "value": None},
    {"color": "orange", "value": -0.15},
    {"color": "yellow", "value": -0.09},
    {"color": "green",  "value": -0.03},
]
RAIN_TOTAL = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 0.1},
    {"color": "orange", "value": 0.5},
    {"color": "red",    "value": 1.0},
]
RAIN_INT = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 0.01},
    {"color": "orange", "value": 0.1},
    {"color": "red",    "value": 0.4},
]
CPU = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 50.0},
    {"color": "orange", "value": 75.0},
    {"color": "red",    "value": 90.0},
]
MEM = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 70.0},
    {"color": "orange", "value": 85.0},
    {"color": "red",    "value": 95.0},
]
GPU_TEMP = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 70.0},
    {"color": "orange", "value": 80.0},
    {"color": "red",    "value": 87.0},
]
GPU_UTIL = [
    {"color": "green",  "value": None},
    {"color": "blue",   "value": 25.0},
    {"color": "yellow", "value": 75.0},
    {"color": "orange", "value": 95.0},
]
DISK = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 70.0},
    {"color": "orange", "value": 85.0},
    {"color": "red",    "value": 95.0},
]
HUMIDITY = [
    {"color": "blue",   "value": None},
    {"color": "green",  "value": 30.0},
    {"color": "yellow", "value": 60.0},
    {"color": "orange", "value": 70.0},
    {"color": "red",    "value": 80.0},
]
DRIVE_TEMP = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 45.0},
    {"color": "orange", "value": 55.0},
    {"color": "red",    "value": 65.0},
]
SMC_TEMP = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 50.0},
    {"color": "orange", "value": 65.0},
    {"color": "red",    "value": 80.0},
]
LIVENESS = [
    {"color": "green",  "value": None},
    {"color": "yellow", "value": 60.0},
    {"color": "orange", "value": 180.0},
    {"color": "red",    "value": 600.0},
]
NEUTRAL_BLUE = [{"color": "blue", "value": None}]


# ---------- Panels -----------------------------------------------------------

panels = []

# --- Banner ------------------------------------------------------------------
panels.append(text_panel(
    panel_id=1,
    content=(
        "## Kitchen Sink -- Weather + Fleet  \n"
        "Left half: outdoor and indoor weather. Right half: bobcat / lion / "
        "tiger. Top tiles are now; lower bands are history and deep stats."
    ),
    gridpos={"h": 2, "w": 24, "x": 0, "y": 0},
))

# --- NOW row A (y=2) ---------------------------------------------------------
panels.append(stat_panel(
    panel_id=2, title="Temp", description="Outdoor temperature (Tempest).",
    flux_text=flux("01_wx_temp.flux"), unit="fahrenheit",
    thresholds_steps=TEMP_F, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 0, "y": 2},
))
panels.append(stat_panel(
    panel_id=3, title="Feels Like",
    description="Apparent temperature (Tempest feels_like).",
    flux_text=flux("02_wx_feels.flux"), unit="fahrenheit",
    thresholds_steps=TEMP_F, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 3, "y": 2},
))
panels.append(stat_panel(
    panel_id=4, title="Wind",
    description="1-minute mean wind speed (Tempest).",
    flux_text=flux("03_wx_wind.flux"), unit="velocitymph",
    thresholds_steps=WIND, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 6, "y": 2},
))
panels.append(stat_panel(
    panel_id=5, title="Gust",
    description="Latest wind gust (Tempest).",
    flux_text=flux("04_wx_gust.flux"), unit="velocitymph",
    thresholds_steps=WIND, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 9, "y": 2},
))
panels.append(stat_panel(
    panel_id=6, title="Bobcat CPU",
    description="Intel MacBook CPU% (Telegraf cpu-total).",
    flux_text=flux("20_sys_bobcat_cpu.flux"), unit="percent",
    thresholds_steps=CPU, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 12, "y": 2},
))
panels.append(stat_panel(
    panel_id=7, title="Lion CPU",
    description="Alienware (Windows) CPU% (Telegraf cpu-total).",
    flux_text=flux("21_sys_lion_cpu.flux"), unit="percent",
    thresholds_steps=CPU, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 15, "y": 2},
))
panels.append(stat_panel(
    panel_id=8, title="Tiger CPU",
    description="Synology NAS CPU% (SNMP, 100 - idle).",
    flux_text=flux("22_sys_tiger_cpu.flux"), unit="percent",
    thresholds_steps=CPU, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 18, "y": 2},
))
panels.append(stat_panel(
    panel_id=9, title="GPU Temp",
    description="Lion NVIDIA GPU core temperature.",
    flux_text=flux("26_sys_gpu_temp.flux"), unit="celsius",
    thresholds_steps=GPU_TEMP, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 21, "y": 2},
))

# --- NOW row B (y=6) ---------------------------------------------------------
panels.append(stat_panel(
    panel_id=10, title="Pressure",
    description="Local barometric pressure (Tempest). Trend tile alerts.",
    flux_text=flux("05_wx_pressure.flux"), unit="inhg",
    thresholds_steps=PRESS_NEUTRAL, decimals=2, color_mode="value",
    gridpos={"h": 4, "w": 3, "x": 0, "y": 6},
))
panels.append(stat_panel(
    panel_id=11, title="3h Trend",
    description="Pressure change over 3h. Sharp fall = storm imminent.",
    flux_text=flux("06_wx_pressure_trend.flux"), unit="inhg",
    thresholds_steps=TREND, decimals=3,
    gridpos={"h": 4, "w": 3, "x": 3, "y": 6},
))
panels.append(stat_panel(
    panel_id=12, title="Rain Today",
    description="Rain since local midnight (mm -> in).",
    flux_text=flux("07_wx_rain_today.flux"), unit="lengthin",
    thresholds_steps=RAIN_TOTAL, decimals=2,
    gridpos={"h": 4, "w": 3, "x": 6, "y": 6},
))
panels.append(stat_panel(
    panel_id=13, title="Rain Rate",
    description="Current precipitation intensity (in/h).",
    flux_text=flux("08_wx_rain_intensity.flux"), unit="short",
    thresholds_steps=RAIN_INT, decimals=2,
    gridpos={"h": 4, "w": 3, "x": 9, "y": 6},
))
panels.append(stat_panel(
    panel_id=14, title="Bobcat Mem",
    description="Bobcat memory used% (file cache counts as used on macOS).",
    flux_text=flux("23_sys_bobcat_mem.flux"), unit="percent",
    thresholds_steps=MEM, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 12, "y": 6},
))
panels.append(stat_panel(
    panel_id=15, title="Lion Mem",
    description="Lion memory used%.",
    flux_text=flux("24_sys_lion_mem.flux"), unit="percent",
    thresholds_steps=MEM, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 15, "y": 6},
))
panels.append(stat_panel(
    panel_id=16, title="Tiger Mem",
    description="Tiger memory used% (computed from SNMP UCD fields).",
    flux_text=flux("25_sys_tiger_mem.flux"), unit="percent",
    thresholds_steps=MEM, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 18, "y": 6},
))
panels.append(stat_panel(
    panel_id=17, title="GPU Util",
    description="Lion GPU compute utilization %.",
    flux_text=flux("27_sys_gpu_util.flux"), unit="percent",
    thresholds_steps=GPU_UTIL, decimals=0,
    gridpos={"h": 4, "w": 3, "x": 21, "y": 6},
))

# --- HISTORY band (y=10, h=8) ------------------------------------------------
panels.append(timeseries_panel(
    panel_id=18, title="Outdoor Temp History",
    description="Temp / feels-like / dew point across the time range, smoothed.",
    flux_text=flux("09_wx_temp_history.flux"), unit="fahrenheit",
    thresholds_steps=NEUTRAL_BLUE,
    gridpos={"h": 8, "w": 6, "x": 0, "y": 10}, fill_opacity=6,
))
panels.append(timeseries_panel(
    panel_id=19, title="Wind History",
    description="Wind speed with gust/lull envelope, smoothed.",
    flux_text=flux("10_wx_wind_history.flux"), unit="velocitymph",
    thresholds_steps=WIND,
    gridpos={"h": 8, "w": 6, "x": 6, "y": 10}, fill_opacity=6,
    field_overrides=[
        {"matcher": {"id": "byName", "options": "Gust"},
         "properties": [{"id": "custom.lineStyle",
                         "value": {"fill": "dash", "dash": [8, 6]}},
                        {"id": "custom.fillOpacity", "value": 0}]},
        {"matcher": {"id": "byName", "options": "Lull"},
         "properties": [{"id": "custom.lineStyle",
                         "value": {"fill": "dash", "dash": [8, 6]}},
                        {"id": "custom.fillOpacity", "value": 0}]},
    ],
))
panels.append(timeseries_panel(
    panel_id=20, title="Fleet CPU History",
    description="CPU% per machine over the time range.",
    flux_text=flux("28_sys_cpu_history.flux"), unit="percent",
    thresholds_steps=CPU,
    gridpos={"h": 8, "w": 6, "x": 12, "y": 10}, fill_opacity=8,
))
panels.append(timeseries_panel(
    panel_id=21, title="Fleet Network",
    description="rx+tx bytes/sec per machine (derivative of counters).",
    flux_text=flux("29_sys_net_history.flux"), unit="Bps",
    thresholds_steps=NEUTRAL_BLUE,
    gridpos={"h": 8, "w": 6, "x": 18, "y": 10}, fill_opacity=8,
))

# --- DEEP band (y=18, h=9) ---------------------------------------------------
panels.append(timeseries_panel(
    panel_id=22, title="Indoor Room Temps",
    description="Basement / main hall / upstairs temperatures, smoothed.",
    flux_text=flux("11_indoor_temp_history.flux"), unit="fahrenheit",
    thresholds_steps=NEUTRAL_BLUE,
    gridpos={"h": 9, "w": 8, "x": 0, "y": 18}, fill_opacity=6,
))
panels.append(timeseries_panel(
    panel_id=23, title="Lion GPU Utilization",
    description="GPU engine utilization: compute / mem ctrl / encoder / decoder.",
    flux_text=flux("30_sys_gpu_util_history.flux"), unit="percent",
    thresholds_steps=GPU_UTIL,
    gridpos={"h": 9, "w": 8, "x": 8, "y": 18}, fill_opacity=8,
    min_value=0, max_value=100,
))
panels.append(timeseries_panel(
    panel_id=24, title="Tiger Drive Temps",
    description="Per-drive temperatures on the Synology (8 bays).",
    flux_text=flux("31_sys_drive_temps_history.flux"), unit="celsius",
    thresholds_steps=DRIVE_TEMP,
    gridpos={"h": 9, "w": 8, "x": 16, "y": 18}, fill_opacity=4,
))

# --- BOTTOM strip (y=27, h=5) ------------------------------------------------
panels.append(bargauge_panel(
    panel_id=25, title="Indoor Humidity",
    description="Current relative humidity per room (+ outdoor).",
    flux_text=flux("12_indoor_humidity.flux"), unit="percent",
    thresholds_steps=HUMIDITY, decimals=0,
    gridpos={"h": 5, "w": 6, "x": 0, "y": 27},
    min_value=0, max_value=100,
))
panels.append(bargauge_panel(
    panel_id=26, title="Disk Capacity",
    description="Used % per volume across the fleet.",
    flux_text=flux("33_sys_disk_capacity.flux"), unit="percent",
    thresholds_steps=DISK, decimals=0,
    gridpos={"h": 5, "w": 6, "x": 6, "y": 27},
    min_value=0, max_value=100,
))
panels.append(stat_panel(
    panel_id=27, title="Bobcat Temps",
    description="Bobcat SMC CPU + battery temperatures (now).",
    flux_text=flux("34_sys_bobcat_temps.flux"), unit="celsius",
    thresholds_steps=SMC_TEMP, decimals=0, values=True,
    gridpos={"h": 5, "w": 4, "x": 12, "y": 27},
))
panels.append(stat_panel(
    panel_id=28, title="Last Seen",
    description="Seconds since each machine last wrote data.",
    flux_text=[
        flux("35_sys_lastseen_bobcat.flux"),
        flux("36_sys_lastseen_lion.flux"),
        flux("37_sys_lastseen_tiger.flux"),
    ],
    unit="s", thresholds_steps=LIVENESS, decimals=0,
    gridpos={"h": 5, "w": 8, "x": 16, "y": 27},
))


# ---------- Write per-panel JSONs --------------------------------------------

panel_files = [
    "01_banner.panel.json",
    "02_wx_temp.panel.json",
    "03_wx_feels.panel.json",
    "04_wx_wind.panel.json",
    "05_wx_gust.panel.json",
    "06_sys_bobcat_cpu.panel.json",
    "07_sys_lion_cpu.panel.json",
    "08_sys_tiger_cpu.panel.json",
    "09_sys_gpu_temp.panel.json",
    "10_wx_pressure.panel.json",
    "11_wx_pressure_trend.panel.json",
    "12_wx_rain_today.panel.json",
    "13_wx_rain_intensity.panel.json",
    "14_sys_bobcat_mem.panel.json",
    "15_sys_lion_mem.panel.json",
    "16_sys_tiger_mem.panel.json",
    "17_sys_gpu_util.panel.json",
    "18_wx_temp_history.panel.json",
    "19_wx_wind_history.panel.json",
    "20_sys_cpu_history.panel.json",
    "21_sys_net_history.panel.json",
    "22_indoor_temp_history.panel.json",
    "23_sys_gpu_util_history.panel.json",
    "24_sys_drive_temps_history.panel.json",
    "25_indoor_humidity.panel.json",
    "26_sys_disk_capacity.panel.json",
    "27_sys_bobcat_temps.panel.json",
    "28_sys_lastseen.panel.json",
]
panel_paths = []
for fname, panel in zip(panel_files, panels):
    p = BASE / fname
    write_json(p, panel)
    panel_paths.append(p)


# ---------- Dashboard --------------------------------------------------------

dashboard = dashboard_envelope(
    title="Kitchen Sink",
    uid="kitchen-sink-v1",
    description=(
        "Single-screen, no-scroll wallboard combining weather (Tempest / "
        "Cobham Ln outdoor + indoor room sensors) and the bobcat / lion / "
        "tiger fleet. Built for a 4K monitor in kiosk mode. Reuses the "
        "verified Flux from the Weather/ and Systems/ dashboards."
    ),
    tags=["weather", "systems", "kitchen-sink", "wallboard", "library"],
    panels=panels,
    time_from="now-6h",
    time_to="now",
    refresh="30s",
    links=[{
        "asDropdown": True,
        "icon": "external link",
        "includeVars": False,
        "keepTime": True,
        "tags": ["library"],
        "targetBlank": False,
        "title": "All dashboards",
        "tooltip": "",
        "type": "dashboards",
    }],
)
dashboard_path = BASE / "kitchensink_dashboard.json"
write_json(dashboard_path, dashboard)


# ---------- Validation -------------------------------------------------------

flux_paths = sorted(BASE.glob("*.flux"))
ok = run_validation(panel_paths, dashboard_path, flux_paths)
sys.exit(0 if ok else 1)
