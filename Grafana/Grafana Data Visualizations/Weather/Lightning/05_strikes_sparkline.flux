// =============================================================================
// PANEL: Lightning -- Strikes Sparkline (Rolling 1hr count)
// Category: Glanceable context (companion to the four stat panels)
// =============================================================================
// PURPOSE
//   Show how the rolling 1-hour strike count has evolved across the dashboard
//   time range. Lives below the four stat tiles to give the "story" behind the
//   current values. Honors v.timeRangeStart/Stop so it scales with the
//   dashboards time picker.
//
// FOLLOWS THE projects BUFFER-AWARE SMOOTHING CONVENTION
//   smooth_n is tunable per entity. With strike data being bursty (single
//   strikes can spike the 1hr counter), a small smoothing window (n=5)
//   visually settles isolated points without hiding real activity.
//
// ENTITY
//   cobham_ln_lightning_count_last_1_hr
//
// GRAFANA PANEL CONFIG
//   Panel type     : Time series
//   Unit           : short / none (or "Strikes")
//   Line interpolation : Smooth (or Linear)
//   Fill opacity   : 10-20
//   Stack series   : Off
//   Show points    : Auto
//   Thresholds (overlay, same as Strikes Last Hour stat):
//     orange at 1, red at 6
//     Show thresholds as lines (no fill) for visual reference
// =============================================================================

// --- PANEL CONFIGURATION ---
// smooth_n is small because cobham_ln_lightning_count_last_1_hr only samples
// ~every 30 min -- over a typical 6h dashboard window you will have ~12 points
// and smoothing too aggressively will erase real spikes. Bump higher only if
// you regularly look at multi-day ranges.
smooth_n = 3
// ---------------------------

start_ns  = int(v: v.timeRangeStart)
window_ns = int(v: v.windowPeriod)

// Buffers so the moving average is seeded before the visible window begins.
ma_buffer_ns   = window_ns * smooth_n
seed_buffer_ns = int(v: 5m)

queryStart = time(v: start_ns - ma_buffer_ns - seed_buffer_ns)

from(bucket: "homeassistant")
  |> range(start: queryStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_lightning_count_last_1_hr")
  |> filter(fn: (r) => r["_field"] == "value")

  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: true)
  |> fill(usePrevious: true)

  // Apply per-entity smoothing
  |> movingAverage(n: smooth_n)

  // Crop back to the dashboards visible range
  |> filter(fn: (r) => r["_time"] >= v.timeRangeStart)

  // Shape and rename for human-readable legend / tooltip
  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {cobham_ln_lightning_count_last_1_hr: "Strikes (rolling 1 hr)"})

  |> yield(name: "Strikes Rolling 1hr")
