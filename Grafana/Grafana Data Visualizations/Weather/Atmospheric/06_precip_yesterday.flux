// =============================================================================
// PANEL: Atmospheric -- Precipitation Yesterday
// Category: Retrospective (yesterdays daily total)
// =============================================================================
// PURPOSE
//   Total precipitation that fell yesterday, for comparison with todays
//   running total. Provides "was yesterday wet or dry?" context.
//
// ENTITY
//   cobham_ln_precipitation_yesterday (mm) -- updates once per day. The
//   resolution stat (~41000s, ~11h) reflects the long inter-record gap
//   rather than any sensor latency. -36h lookback is safe.
//
//   Converted to inches in Flux to match the project unit convention.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : length / inches (lengthin)
//   Decimals       : 2
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds: same as 05_precip_today.flux for visual consistency.
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -36h, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_precipitation_yesterday")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  // mm -> inches
  |> map(fn: (r) => ({r with _value: float(v: r._value) * 0.0393701}))

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {cobham_ln_precipitation_yesterday: "Yesterday (in)"})

  |> yield(name: "Precipitation Yesterday")
