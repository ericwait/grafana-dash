// =============================================================================
// PANEL: Wind -- Current Speed
// Category: Glanceable (quick decision-making)
// =============================================================================
// PURPOSE
//   Show the most recent 1-minute averaged wind speed in mph. Pairs with the
//   Gust stat for the "is it windy right now and how rough?" read.
//
// ENTITY
//   tempest_wind_speed_average -- 1-minute mean from local Tempest UDP.
//   Unit: mph. Resolution ~60s.
//
// WHY NO SMOOTHING / BUFFER WINDOW
//   "Right now" stat. The companion sparkline panel (05_speed_envelope.flux)
//   shows the smoothed history across the dashboard time range.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : velocity / miles per hour (mph)
//   Decimals       : 1
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds (Absolute, ascending -- MORE wind = more attention):
//     green  : -Infinity   (calm, < 10 mph)
//     yellow : 10          (breezy, 10-20 mph)
//     orange : 20          (strong, 20-30 mph)
//     red    : 30          (heavy/dangerous, > 30 mph)
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -10m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_wind_speed_average")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {tempest_wind_speed_average: "Wind (mph)"})

  |> yield(name: "Wind Speed")
