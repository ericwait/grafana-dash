// =============================================================================
// PANEL: Lightning -- Strikes in Last Hour
// Category: Glanceable (quick decision-making)
// =============================================================================
// PURPOSE
//   Count of detected strikes in the past 60 minutes. Tells you the storms
//   *intensity* (one stray strike vs. an active cell overhead) and pairs with
//   the trend panel to answer "is this getting worse?"
//
// ENTITY
//   cobham_ln_lightning_count_last_1_hr -- rolling 1-hour counter from the
//   WeatherFlow cloud API. Sample resolution ~32 min average -- the counter is
//   maintained continuously upstream but this users Influx only sees updates
//   when the cloud API publishes. Already an integer count, no aggregation.
//
// WHY NO SMOOTHING
//   "Right now" stat. The companion sparkline panel
//   (05_strikes_sparkline.flux) shows the smoothed history.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : short / none (or "Strikes")
//   Decimals       : 0
//   Color mode     : Background
//   Graph mode     : None
//   Text mode      : Value and name
//   Thresholds (Absolute, ascending -- MORE strikes = WORSE):
//     green  : -Infinity   (0)
//     orange : 1           (1-5 strikes, isolated activity)
//     red    : 6           (>= 6 strikes, active cell)
// =============================================================================

from(bucket: "homeassistant")
  // -2h lookback because cobham_ln_lightning_count_last_1_hr only updates
  // ~every 30 min on average; -10m would frequently return empty during quiet
  // periods even though the latest value is still meaningful.
  |> range(start: -2h, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_lightning_count_last_1_hr")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {cobham_ln_lightning_count_last_1_hr: "Strikes (1 hr)"})

  |> yield(name: "Strikes Last Hour")
