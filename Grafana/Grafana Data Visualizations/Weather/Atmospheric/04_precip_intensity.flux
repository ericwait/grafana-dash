// =============================================================================
// PANEL: Atmospheric -- Current Precipitation Intensity
// Category: Glanceable
// =============================================================================
// PURPOSE
//   How hard is it raining right now, in inches per hour. The single most
//   useful "is it raining" indicator -- the value answers the question
//   directly. Companion to the daily total and duration stats.
//
// ENTITY
//   tempest_precipitation_intensity -- in/h, from local UDP. Resolution
//   ~12 min (697s) -- this is the panel-side latency in seeing rain start.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : velocity / inches per hour (custom -- use "in/h" suffix)
//                    Closest built-in unit is "Inches per hour" if available;
//                    otherwise use "short" with a manual unit suffix.
//   Decimals       : 2
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds (Absolute, ascending -- more intense rain = darker color):
//     green  : -Infinity   (no rain or trace)
//     yellow : 0.01        (any measurable rain)
//     orange : 0.1         (moderate rain)
//     red    : 0.4         (heavy rain / downpour)
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -30m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_precipitation_intensity")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {tempest_precipitation_intensity: "Intensity (in/h)"})

  |> yield(name: "Precipitation Intensity")
