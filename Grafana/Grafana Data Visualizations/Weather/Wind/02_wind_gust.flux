// =============================================================================
// PANEL: Wind -- Current Gust
// Category: Glanceable (quick decision-making)
// =============================================================================
// PURPOSE
//   Show the maximum gust observed in the last minute. Together with the
//   average speed and the gust spread, this answers "is the wind dangerous
//   right now?" High gusts threaten outdoor structures and activities even
//   when the average speed looks mild.
//
// ENTITY
//   tempest_wind_gust -- 1-minute maximum from local Tempest UDP.
//   Unit: mph. Resolution ~60s.
//
// WHY NO SMOOTHING / BUFFER WINDOW
//   "Right now" stat. See notes in 01_wind_speed.flux.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : velocity / miles per hour (mph)
//   Decimals       : 1
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds (Absolute, ascending -- gust thresholds shifted higher than
//   the average-speed thresholds because gusts naturally exceed the mean):
//     green  : -Infinity   (< 15 mph)
//     yellow : 15          (15-25 mph)
//     orange : 25          (25-40 mph)
//     red    : 40          (> 40 mph -- damaging gusts)
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -10m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_wind_gust")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {tempest_wind_gust: "Gust (mph)"})

  |> yield(name: "Wind Gust")
