// =============================================================================
// PANEL: Atmospheric -- Pressure History
// Category: Retrospective
// =============================================================================
// PURPOSE
//   Smoothed barometric pressure across the dashboard time range. Pairs with
//   the current and 3h-trend stats above to show the storm-watch story across
//   any user-chosen window. A 24h range typically shows the gentle diurnal
//   oscillation; a 7d range shows the underlying high/low pressure systems.
//
// FOLLOWS THE BUFFER-AWARE SMOOTHING CONVENTION
//   Pressure data is naturally smooth; small smoothing (n=5) removes
//   sensor noise without affecting the trend shape.
//
// ENTITY
//   tempest_air_pressure (inHg, ~70s)
//
// GRAFANA PANEL CONFIG
//   Panel type     : Time series
//   Unit           : pressure / inches of mercury (inhg)
//   Line width     : 2
//   Fill opacity   : 8
//   Connect nulls  : Always
//   Y-axis         : auto (range will naturally be tight; do not force a fixed
//                    min/max because elevation shifts the absolute window).
// =============================================================================

// --- PANEL CONFIGURATION ---
smooth_n = 5
// ---------------------------

start_ns  = int(v: v.timeRangeStart)
window_ns = int(v: v.windowPeriod)

ma_buffer_ns   = window_ns * smooth_n
seed_buffer_ns = int(v: 2m)

queryStart = time(v: start_ns - ma_buffer_ns - seed_buffer_ns)

from(bucket: "homeassistant")
  |> range(start: queryStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_air_pressure")
  |> filter(fn: (r) => r["_field"] == "value")

  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: true)
  |> fill(usePrevious: true)
  |> movingAverage(n: smooth_n)

  |> filter(fn: (r) => r["_time"] >= v.timeRangeStart)

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {tempest_air_pressure: "Pressure (inHg)"})

  |> yield(name: "Pressure History")
