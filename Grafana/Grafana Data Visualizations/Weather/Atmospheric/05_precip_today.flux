// =============================================================================
// PANEL: Atmospheric -- Precipitation Today
// Category: Retrospective (running daily total)
// =============================================================================
// PURPOSE
//   Total precipitation accumulated since midnight today. Updates throughout
//   the day -- effectively a "rain so far today" running counter.
//
// NEW PATTERN: UNIT CONVERSION IN FLUX
//   cobham_ln_precipitation_today is stored in millimeters. The project unit
//   for precipitation is inches. We convert via map() inside Flux so the
//   panel displays inches without needing Grafana-side conversion.
//
//     mm * 0.0393701 = inches
//     (equivalently mm / 25.4 = inches)
//
//   The conversion factor is hardcoded; if we ever switch the project unit
//   away from inches, update this map step and the unit code in the panel.
//
// ENTITY
//   cobham_ln_precipitation_today (mm, ~17 min resolution from cloud API).
//   Resets to 0 at midnight local time. No tempest_* equivalent; this is
//   the canonical "daily total" entity.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : length / inches (lengthin)
//   Decimals       : 2
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds (Absolute, ascending -- more rain = noteworthy):
//     green  : -Infinity   (dry day)
//     yellow : 0.1         (light rain day)
//     orange : 0.5         (notable rain)
//     red    : 1.0         (heavy/significant rainfall day)
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -2h, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_precipitation_today")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  // Convert mm to inches in-place.
  |> map(fn: (r) => ({r with _value: float(v: r._value) * 0.0393701}))

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {cobham_ln_precipitation_today: "Today (in)"})

  |> yield(name: "Precipitation Today")
