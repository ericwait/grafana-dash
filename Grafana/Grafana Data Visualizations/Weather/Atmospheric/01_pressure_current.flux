// =============================================================================
// PANEL: Atmospheric -- Current Pressure
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current barometric pressure in inHg. The absolute value alone is not very
//   actionable -- what matters for storm prediction is the trend (see panel
//   02_pressure_trend_3h.flux). This stat is the anchor reading; the trend
//   stat next to it provides the storm-watch interpretation.
//
// ENTITY
//   tempest_air_pressure -- local barometric pressure from Tempest UDP.
//   Unit: inHg. Resolution ~70s.
//
//   NOTE: This is LOCAL barometric, NOT sea-level adjusted. At elevation the
//   reading will be lower than the "29.92 inHg" sea-level norm by roughly
//   0.001 inHg per foot. The cobham_ln_pressure_sea_level entity exists if you
//   prefer the sea-level value; swap the entity name to use it.
//
// WHY NO SMOOTHING / BUFFER WINDOW
//   Spot-value stat. The companion history panel (03) shows the smoothed
//   trend across the dashboard time range.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : pressure / inches of mercury (inhg)
//   Decimals       : 2
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds     : single neutral color (no threshold drama -- the trend
//                    panel does the alerting). Use Grafana defaults or set a
//                    single blue/gray step.
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -10m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_air_pressure")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {tempest_air_pressure: "Pressure (inHg)"})

  |> yield(name: "Current Pressure")
