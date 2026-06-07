#!/usr/bin/env python3
"""
Shared Grafana panel factories for the Grafana Data Visualizations project.

Each per-dashboard build script (Weather/Lightning/build_lightning.py,
Weather/Wind/build_wind.py, Weather/Atmospheric/build_atmospheric.py, and
anything we add later) imports the factories from here. ASCII discipline,
panel structure defaults, and the dashboard envelope live in one place so
behavior changes propagate cleanly.

Conventions enforced here:
  - Stat panels show only the value (textMode="value"). The panel title above
    is doing the labeling work; repeating it inside the tile is redundant.
  - Threshold mode is absolute.
  - Datasource UID is "${DS_INFLUXDB}" -- Grafanas import dialog will resolve
    the placeholder to the users actual InfluxDB datasource.

Usage from a build script:

    import sys, json
    from pathlib import Path
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
    from grafana_panels import (
        DS_REF, PLUGIN_VERSION,
        stat_panel, timeseries_panel, dashboard_envelope, run_validation,
    )

    flux_01 = (BASE / "01_thing.flux").read_text()
    panels = [stat_panel(panel_id=1, title="Thing", flux_text=flux_01, ...)]
    dashboard = dashboard_envelope(title="My Dashboard", panels=panels, ...)
    ...
"""
import json
from pathlib import Path
from typing import Iterable, List, Optional, Tuple


# ---------- Constants --------------------------------------------------------

DS_REF = {"type": "influxdb", "uid": "${DS_INFLUXDB}"}
PLUGIN_VERSION = "10.4.0"


# ---------- Panel factories --------------------------------------------------

def stat_panel(
    *,
    panel_id: int,
    title: str,
    description: str,
    flux_text,
    unit: str,
    thresholds_steps: List[dict],
    decimals: int = 1,
    gridpos: Optional[dict] = None,
    mappings: Optional[List[dict]] = None,
    color_mode: str = "background",
    values: bool = False,
    text_mode: Optional[str] = None,
    orientation: str = "auto",
    display_name: Optional[str] = None,
) -> dict:
    """Build a Grafana Stat panel JSON object.

    Args:
      panel_id: unique numeric id within the dashboard.
      title: display title shown above the tile.
      description: tooltip text shown when the user hovers the i icon.
      flux_text: either a single Flux query string (single-target panel) or
                 a list of strings (multi-target panel; each entry gets its
                 own refId A, B, C, ... and renders as a separate field in
                 the stat panel). Use the multi-target form when you have
                 several distinct queries (one per labeled metric) and want
                 each as its own mini-tile inside the panel; each query
                 should `rename` its _value column to the label you want
                 displayed.
      unit: Grafana unit code (e.g., "lengthmi", "velocitymph", "s", "percent").
      thresholds_steps: list of dicts like [{"color": "red", "value": None}, ...]
                        in ascending order.
      decimals: number of decimal places shown.
      gridpos: dict with h/w/x/y; dashboard layout is 24 wide.
      mappings: optional value mappings (e.g., null -> "No data").
      color_mode: "background" (full tile color), "value" (text only), "none".
      values: False -> reduce all series to a single value (default, single
              tile). True -> show one mini-tile PER series in the result;
              use for queries that return multiple labeled series (via
              union + set(_field)). Pairs naturally with
              text_mode="value_and_name" so each mini-tile shows its label.
      text_mode: what to display in the tile. None (the default) picks
                 "value" for single-value panels and "value_and_name" for
                 multi-value (values=True) panels. Explicit values:
                 "value" (just the number), "value_and_name" (label + value),
                 "name" (label only), "none" (no text, just background).
      orientation: "auto", "horizontal" (mini-tiles side by side), or
                   "vertical" (mini-tiles stacked). Only meaningful when
                   values=True.
      display_name: override the displayName field config (the label shown
                    inside the tile). Default is the panel title. Set to
                    "${__field.name}" when values=True so each mini-tile
                    shows its own series name instead of every tile sharing
                    the panel title.
    """
    # Sensible default for text_mode: hide the redundant label on single-
    # value tiles (the panel title above is already the label), and show
    # both label and value on multi-value tiles.
    if text_mode is None:
        text_mode = "value_and_name" if values else "value"

    # Build the targets list. Single string -> one refId "A"; list of
    # strings -> refIds A, B, C, ... one per query.
    if isinstance(flux_text, str):
        targets = [{"datasource": DS_REF, "query": flux_text, "refId": "A"}]
        is_multi_query = False
    else:
        targets = [
            {
                "datasource": DS_REF,
                "query": q,
                "refId": chr(ord("A") + i),
            }
            for i, q in enumerate(flux_text)
        ]
        is_multi_query = True

    # Sensible default for displayName:
    # - Multi-query panels: each query renames its own _value column, so
    #   show that column name as the per-tile label.
    # - Single-query with values=True: same -- per-series labels from the
    #   query's set/group structure.
    # - Single-query, single value: just show the panel title.
    if display_name is None:
        if is_multi_query or values:
            display_name = "${__field.name}"
        else:
            display_name = title

    # Multi-query implies multi-value rendering (otherwise the panel would
    # collapse all queries to one number). Flip values=True automatically
    # if the caller did not set it.
    if is_multi_query and not values:
        values = True
        if text_mode == "value":
            text_mode = "value_and_name"

    return {
        "datasource": DS_REF,
        "description": description,
        "fieldConfig": {
            "defaults": {
                "color": {"mode": "thresholds"},
                "decimals": decimals,
                "displayName": display_name,
                "mappings": mappings or [],
                "thresholds": {"mode": "absolute", "steps": thresholds_steps},
                "unit": unit,
            },
            "overrides": [],
        },
        "gridPos": gridpos,
        "id": panel_id,
        "options": {
            "colorMode": color_mode,
            "graphMode": "none",
            "justifyMode": "auto",
            "orientation": orientation,
            "reduceOptions": {
                "calcs": ["lastNotNull"],
                "fields": "",
                "values": values,
            },
            "textMode": text_mode,
            "wideLayout": True,
        },
        "pluginVersion": PLUGIN_VERSION,
        "targets": targets,
        "title": title,
        "type": "stat",
    }


def bargauge_panel(
    *,
    panel_id: int,
    title: str,
    description: str,
    flux_text: str,
    unit: str,
    thresholds_steps: List[dict],
    gridpos: Optional[dict] = None,
    decimals: int = 1,
    orientation: str = "horizontal",
    display_mode: str = "lcd",
    show_unfilled: bool = True,
    min_value: float = 0,
    max_value: float = 100,
) -> dict:
    """Build a Grafana Bar Gauge panel JSON object.

    Bargauges shine when you have N labeled values that share an axis
    (percentages, byte counts, latencies). One row per series; the bar
    length is the value, color comes from the thresholds steps.

    The Flux query should return one row per labeled item. The label
    column is typically `_field` set via `set(key: "_field", value: "...")`
    after a `group()` to flatten the result, so Grafana picks it up as
    the series name.

    Args:
      orientation: "horizontal" (label left, bar right) or "vertical"
                   (label top, bar down). Horizontal scales better for
                   long labels.
      display_mode: "basic" (single bar), "gradient" (smooth fill),
                    "lcd" (segmented, most visually striking).
      show_unfilled: True draws a muted background for unused capacity.
      min_value / max_value: bounds for the bar scale. For percent units,
                             0 to 100.
    """
    return {
        "datasource": DS_REF,
        "description": description,
        "fieldConfig": {
            "defaults": {
                "color": {"mode": "thresholds"},
                "decimals": decimals,
                "mappings": [],
                "thresholds": {"mode": "absolute", "steps": thresholds_steps},
                "unit": unit,
                "min": min_value,
                "max": max_value,
            },
            "overrides": [],
        },
        "gridPos": gridpos,
        "id": panel_id,
        "options": {
            "displayMode": display_mode,
            "orientation": orientation,
            "reduceOptions": {
                "calcs": ["lastNotNull"],
                "fields": "",
                "values": False,
            },
            "showUnfilled": show_unfilled,
            "valueMode": "color",
        },
        "pluginVersion": PLUGIN_VERSION,
        "targets": [{"datasource": DS_REF, "query": flux_text, "refId": "A"}],
        "title": title,
        "type": "bargauge",
    }


def timeseries_panel(
    *,
    panel_id: int,
    title: str,
    description: str,
    flux_text: str,
    unit: str,
    thresholds_steps: List[dict],
    gridpos: Optional[dict] = None,
    fill_opacity: int = 8,
    field_overrides: Optional[List[dict]] = None,
    tooltip_mode: str = "single",
    legend_visible: bool = True,
    line_interpolation: str = "smooth",
    line_width: int = 2,
    min_value: Optional[float] = None,
    max_value: Optional[float] = None,
) -> dict:
    """Build a Grafana Time series panel JSON object.

    field_overrides is the raw list of Grafana override entries. Use it to
    style specific series by name -- e.g., dashed lines for "Gust" and "Lull"
    in the wind envelope panel. Pass [] or None for no overrides.

    min_value / max_value hard-pin the Y axis. Leave both None for Grafana's
    auto-scaling (the default). Set them (e.g., 0 / 100 for a percent panel)
    so the axis does not rescale as values move -- keeping the visual
    baseline stable across refreshes and across sibling panels.
    """
    defaults = {
        "color": {"mode": "palette-classic"},
        "custom": {
            "drawStyle": "line",
            "lineInterpolation": line_interpolation,
            "lineWidth": line_width,
            "fillOpacity": fill_opacity,
            "gradientMode": "opacity",
            "spanNulls": True,
            "showPoints": "never",
            "stacking": {"mode": "none", "group": "A"},
            "axisPlacement": "auto",
            "scaleDistribution": {"type": "linear"},
            "thresholdsStyle": {"mode": "line"},
        },
        "thresholds": {"mode": "absolute", "steps": thresholds_steps},
        "unit": unit,
    }
    if min_value is not None:
        defaults["min"] = min_value
    if max_value is not None:
        defaults["max"] = max_value
    return {
        "datasource": DS_REF,
        "description": description,
        "fieldConfig": {
            "defaults": defaults,
            "overrides": field_overrides or [],
        },
        "gridPos": gridpos,
        "id": panel_id,
        "options": {
            "tooltip": {"mode": tooltip_mode, "sort": "none"},
            "legend": {
                "showLegend": legend_visible,
                "displayMode": "list",
                "placement": "bottom",
                "calcs": [],
            },
        },
        "pluginVersion": PLUGIN_VERSION,
        "targets": [{"datasource": DS_REF, "query": flux_text, "refId": "A"}],
        "title": title,
        "type": "timeseries",
    }


def text_panel(
    *,
    panel_id: int,
    content: str,
    gridpos: Optional[dict] = None,
    mode: str = "markdown",
    transparent: bool = True,
) -> dict:
    """Build a Grafana Text panel JSON object.

    No datasource, no query -- just static markdown/html content. Handy as a
    banner/header so the dashboard identifies itself even in playlist/kiosk
    mode where the nav bar (and thus the dashboard title) is hidden.

    Args:
      content: markdown (or html) string to render. Keep it ASCII.
      mode: "markdown" (default) or "html".
      transparent: True drops the panel background so the banner blends into
                   the dashboard rather than reading as a tile.
    """
    return {
        "description": "",
        "fieldConfig": {"defaults": {}, "overrides": []},
        "gridPos": gridpos,
        "id": panel_id,
        "options": {
            "mode": mode,
            "content": content,
            "code": {
                "language": "plaintext",
                "showLineNumbers": False,
                "showMiniMap": False,
            },
        },
        "pluginVersion": PLUGIN_VERSION,
        "title": "",
        "transparent": transparent,
        "type": "text",
    }


# ---------- Dashboard envelope -----------------------------------------------

def _infer_required_panel_plugins(panels: List[dict]) -> List[dict]:
    """Walk panels and emit a __requires entry per unique panel `type`.

    Grafanas import dialog uses __requires to confirm the importing
    instance has the panels' plugins installed; missing plugins surface
    as a friendly warning at import time instead of broken panels later.
    """
    seen = {}
    for p in panels:
        ptype = p.get("type")
        if not ptype or ptype in seen:
            continue
        # Friendly display name -- Grafana shows this in the import dialog
        # when the plugin is missing.
        name_map = {
            "stat": "Stat",
            "timeseries": "Time series",
            "table": "Table",
            "bargauge": "Bar gauge",
            "gauge": "Gauge",
            "piechart": "Pie chart",
            "text": "Text",
        }
        seen[ptype] = name_map.get(ptype, ptype.title())
    return [
        {"type": "panel", "id": k, "name": v, "version": ""}
        for k, v in seen.items()
    ]


def dashboard_envelope(
    *,
    title: str,
    uid: str,
    description: str,
    tags: List[str],
    panels: List[dict],
    time_from: str = "now-6h",
    time_to: str = "now",
    refresh: str = "1m",
    links: Optional[List[dict]] = None,
) -> dict:
    """Wrap a list of panels in a Grafana v1 dashboard JSON envelope.

    Grafana 12 imports this and converts to v2alpha1 on the fly.

    links is the raw Grafana dashboard-links list (the row of nav buttons /
    dropdowns at the top of the dashboard). Pass [] or None for none. A
    common entry is a {"type": "dashboards", "tags": [...]} dropdown that
    auto-lists every dashboard carrying the given tag.

    Adds __inputs / __requires / __elements at the top level so the
    import dialog prompts ONCE for the InfluxDB datasource and substitutes
    ${DS_INFLUXDB} across all panel queries automatically. Without
    __inputs, Grafana does not recognize the placeholder as a variable
    and the user has to set the datasource per-panel after import.
    """
    return {
        "__inputs": [
            {
                "name": "DS_INFLUXDB",
                "label": "InfluxDB",
                "description": "",
                "type": "datasource",
                "pluginId": "influxdb",
                "pluginName": "InfluxDB",
            }
        ],
        "__elements": {},
        "__requires": [
            {
                "type": "grafana",
                "id": "grafana",
                "name": "Grafana",
                "version": PLUGIN_VERSION,
            },
            {
                "type": "datasource",
                "id": "influxdb",
                "name": "InfluxDB",
                "version": "1.0.0",
            },
            *_infer_required_panel_plugins(panels),
        ],
        "annotations": {
            "list": [
                {
                    "builtIn": 1,
                    "datasource": {"type": "grafana", "uid": "-- Grafana --"},
                    "enable": True,
                    "hide": True,
                    "iconColor": "rgba(0, 211, 255, 1)",
                    "name": "Annotations & Alerts",
                    "type": "dashboard",
                }
            ]
        },
        "description": description,
        "editable": True,
        "fiscalYearStartMonth": 0,
        "graphTooltip": 0,
        "id": None,
        "links": links or [],
        "liveNow": False,
        "panels": panels,
        "refresh": refresh,
        "schemaVersion": 39,
        "tags": tags,
        "templating": {"list": []},
        "time": {"from": time_from, "to": time_to},
        "timepicker": {},
        "timezone": "browser",
        "title": title,
        "uid": uid,
        "version": 1,
        "weekStart": "",
    }


# ---------- ASCII validation -------------------------------------------------

def _scan(path: Path) -> Tuple[int, int, int]:
    """Return (non_ascii_byte_count, apostrophe_count, \\uXXXX_escape_count)."""
    text = path.read_text()
    non_ascii = sum(1 for c in text if ord(c) > 127)
    apos = text.count("'")
    uesc = 0
    i = 0
    while i + 6 <= len(text):
        if (text[i] == "\\"
                and text[i + 1] == "u"
                and all(c in "0123456789abcdefABCDEF" for c in text[i + 2: i + 6])):
            uesc += 1
            i += 6
        else:
            i += 1
    return non_ascii, apos, uesc


def run_validation(
    panel_paths: Iterable[Path],
    dashboard_path: Path,
    flux_paths: Iterable[Path],
) -> bool:
    """Print a per-file validation report and return True if all clean.

    A file is considered clean if it has zero non-ASCII bytes, zero
    apostrophes, and zero \\uXXXX escape sequences. Grafana 12 import has
    historically rejected any of those embedded in Flux query strings.
    """
    print("=== Validation ===")
    issues = 0
    all_paths: List[Path] = (
        list(panel_paths) + [dashboard_path] + list(flux_paths)
    )
    for p in all_paths:
        na, ap, ue = _scan(p)
        if na or ap or ue:
            parts = []
            if na:
                parts.append(f"non-ASCII={na}")
            if ap:
                parts.append(f"apostrophes={ap}")
            if ue:
                parts.append(f"\\uXXXX={ue}")
            print(f"  {p.name}: " + ", ".join(parts))
            issues += 1
        else:
            print(f"  {p.name}: clean")
    if issues:
        print(f"\nFAIL: {issues} artifact(s) need cleanup.")
        return False
    print("\nAll artifacts ASCII-clean.")
    return True


def write_json(path: Path, obj: dict) -> None:
    """Write obj as indented JSON to path. Convenience wrapper."""
    path.write_text(json.dumps(obj, indent=2))
