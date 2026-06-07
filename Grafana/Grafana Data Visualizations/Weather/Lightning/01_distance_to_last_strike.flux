// =============================================================================
// PANEL: Lightning -- Distance to Last Strike
// Category: Glanceable (quick decision-making)
// =============================================================================
// PURPOSE
//   Show the distance (miles) of the most recent detected lightning strike.
//   This is one of three "spot value" stats that together answer the question
//   "do I need to act right now?"
//
// WHY NO SMOOTHING / BUFFER WINDOW
//   The users standard convention uses a moving-average pipeline with a buffer
//   window. That pattern is for *trend* panels. This is a "right now" stat, so
//   we want the literal latest value and we deliberately ignore the dashboard
//   time range for the value lookup (a wide -7d lookback guarantees we find the
//   most recent strike). The sparkline panel (05_strikes_sparkline.flux) is the
//   companion that DOES use the smoothing pattern.
//
// ENTITY
//   cobham_ln_lightning_last_distance -- lower-res cloud API from the Tempest
//   station. Already stored in miles (no unit conversion needed).
//   The tempest_lightning_last_distance equivalent (high-res local UDP) is NOT
//   exported by this HA->Influx setup; cobham_ln_* is the canonical source for
//   all lightning panels in this project.
//   Sample resolution: ~35 min average between records.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : length / miles (mi)
//   Decimals       : 1
//   Color mode     : Background
//   Graph mode     : None  (use the sparkline panel for trend context)
//   Text mode      : Value and name
//   Thresholds (Absolute, ascending -- higher distance = safer):
//     red    : -Infinity   (close strike, < 6 mi)
//     orange : 6           (caution zone, 6-10 mi)
//     green  : 10          (safe, > 10 mi)
//   Value mappings:
//     null / no data -> "--"   (text "No recent strike")
//   No data state  : "No data" with reduce option "Last *"
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -7d, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_lightning_last_distance")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  // Shape and rename for human-readable legend / tooltip
  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {cobham_ln_lightning_last_distance: "Distance (mi)"})

  |> yield(name: "Distance to Last Strike")
