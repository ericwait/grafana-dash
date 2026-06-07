// =============================================================================
// PANEL: Tiger Drill-down -- Drive temperatures history
// Category: Retrospective (bespoke -- Synology)
// =============================================================================
// PURPOSE
//   Per-drive temperature in deg C over the time range, one line per bay.
//   Watching the spread between the coolest and hottest drive over time
//   surfaces a failing drive or a dying chassis fan before a single
//   snapshot would.
//
// ENTITY
//   bucket=systems, _measurement=synology_drive, _field=temperature,
//   machine=tiger; tag id (one line per bay)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "synology_drive")
  |> filter(fn: (r) => r._field == "temperature")
  |> filter(fn: (r) => r.machine == "tiger")
  |> filter(fn: (r) => r._value > 0)
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value", "id"])
  |> rename(columns: {id: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Drive temperatures history")
