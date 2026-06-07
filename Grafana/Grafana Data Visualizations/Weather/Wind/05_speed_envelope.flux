// =============================================================================
// PANEL: Wind -- Speed Envelope (Speed + Gust + Lull over Time)
// Category: Retrospective / context for the four glanceable stats
// =============================================================================
// PURPOSE
//   Time series showing wind speed alongside the gust ceiling and lull floor.
//   The vertical distance between gust and lull at any moment reveals the
//   turbulence character of that period. Spans the dashboard time picker so
//   it doubles as a "what has the wind been doing" review panel.
//
// FOLLOWS THE BUFFER-AWARE SMOOTHING CONVENTION
//   tempest_wind_speed has 2.4-second resolution -- without smoothing, the
//   line is a chaotic mess. Even small smoothing (n=5) settles it without
//   hiding real gust character. Gust and lull are already 1-min rolled so
//   they do not need much.
//
// ENTITIES
//   tempest_wind_speed       -- raw, 2.4s resolution, mph
//   tempest_wind_gust        -- 1-min max, mph
//   tempest_wind_lull        -- 1-min min, mph
//
// GRAFANA PANEL CONFIG
//   Panel type     : Time series
//   Unit           : velocity / miles per hour (mph)
//   Line styling   :
//     "Wind speed"  -> main line, line width 2, fill opacity 10
//     "Gust"        -> dashed line on top, line width 1, no fill
//     "Lull"        -> dashed line below, line width 1, no fill
//   Thresholds     : overlay at 10 (yellow), 20 (orange), 30 (red) -- lines, no fill
//   Legend         : visible, bottom
//   Connect null   : Always
// =============================================================================

// --- PANEL CONFIGURATION ---
// smooth_n is intentionally small because tempest_wind_speed has a 2.4-second
// cadence: very mild smoothing settles the chaos without hiding gust character.
smooth_n = 5
// ---------------------------

start_ns  = int(v: v.timeRangeStart)
window_ns = int(v: v.windowPeriod)

// Buffers so the moving average is seeded before the visible window begins.
ma_buffer_ns   = window_ns * smooth_n
seed_buffer_ns = int(v: 2m)

queryStart = time(v: start_ns - ma_buffer_ns - seed_buffer_ns)

from(bucket: "homeassistant")
  |> range(start: queryStart, stop: v.timeRangeStop)
  |> filter(fn: (r) =>
        r["entity_id"] == "tempest_wind_speed"
     or r["entity_id"] == "tempest_wind_gust"
     or r["entity_id"] == "tempest_wind_lull")
  |> filter(fn: (r) => r["_field"] == "value")

  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: true)
  |> fill(usePrevious: true)

  // Per-entity smoothing -- each series gets the same smooth_n.
  |> movingAverage(n: smooth_n)

  // Crop back to the dashboards visible range.
  |> filter(fn: (r) => r["_time"] >= v.timeRangeStart)

  // Shape and rename for human-readable legend / tooltip.
  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {
      tempest_wind_speed: "Wind speed",
      tempest_wind_gust: "Gust",
      tempest_wind_lull: "Lull",
    })

  |> yield(name: "Wind Envelope")
