// =============================================================================
// PANEL: Atmospheric -- Precipitation Intensity History
// Category: Retrospective
// =============================================================================
// PURPOSE
//   Smoothed precipitation intensity across the dashboard time range. Tells
//   the rain story: when it started, peak intensity, when it stopped. Pairs
//   with the pressure history panel for a complete storm-watch narrative
//   (falling pressure -> rising intensity is the canonical sequence).
//
// FOLLOWS THE BUFFER-AWARE SMOOTHING CONVENTION
//   Light smoothing (n=3) -- precipitation intensity is naturally bursty,
//   so aggressive smoothing would hide real rain events. Lower than the
//   pressure history smoothing (n=5).
//
// ENTITY
//   tempest_precipitation_intensity (in/h, ~12 min resolution).
//
// GRAFANA PANEL CONFIG
//   Panel type     : Time series
//   Unit           : short with "in/h" suffix, or custom unit
//   Line width     : 2
//   Fill opacity   : 20 (the area-under-curve reads as "amount of rain")
//   Gradient mode  : opacity
//   Connect nulls  : Always (treat gaps as zero rain)
//   Thresholds     : overlay lines at 0.1 (yellow) and 0.4 (red) for
//                    moderate / heavy rain reference.
// =============================================================================

// --- PANEL CONFIGURATION ---
smooth_n = 3
// ---------------------------

start_ns  = int(v: v.timeRangeStart)
window_ns = int(v: v.windowPeriod)

ma_buffer_ns   = window_ns * smooth_n
seed_buffer_ns = int(v: 5m)

queryStart = time(v: start_ns - ma_buffer_ns - seed_buffer_ns)

from(bucket: "homeassistant")
  |> range(start: queryStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_precipitation_intensity")
  |> filter(fn: (r) => r["_field"] == "value")

  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: true)
  |> fill(usePrevious: true)
  |> movingAverage(n: smooth_n)

  |> filter(fn: (r) => r["_time"] >= v.timeRangeStart)

  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {tempest_precipitation_intensity: "Intensity (in/h)"})

  |> yield(name: "Precipitation Intensity History")
