// =============================================================================
// PANEL: Atmospheric -- Rain Duration Today
// Category: Retrospective
// =============================================================================
// PURPOSE
//   How many minutes it has rained today. Distinguishes "0.3 inches in a
//   30-minute downpour" from "0.3 inches over 8 hours of drizzle" -- the same
//   total can mean very different weather. Pairs with the daily-total stat.
//
// ENTITY
//   cobham_ln_precipitation_duration_today (minutes) -- resets to 0 at
//   midnight local time. ~67 min resolution.
//
// UNIT HANDLING
//   Stored in minutes. We multiply by 60 in Flux to get seconds so Grafanas
//   built-in "seconds (s)" unit auto-formats nicely as "Xh Ym" or "Xm".
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : Time / seconds (s)   -- Grafana auto-formats to m/h
//   Decimals       : 0
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds (Absolute, ascending -- more rain time = more notable):
//     green  : -Infinity   (no rain time today)
//     yellow : 1800        (30 minutes)
//     orange : 7200        (2 hours)
//     red    : 21600       (6 hours)
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -2h, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_precipitation_duration_today")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  // Convert minutes to seconds for Grafana duration formatting.
  |> map(fn: (r) => ({r with _value: float(v: r._value) * 60.0}))

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {cobham_ln_precipitation_duration_today: "Rain Duration"})

  |> yield(name: "Rain Duration Today")
