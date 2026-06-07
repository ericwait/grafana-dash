// =============================================================================
// PANEL: Lion Drill-down -- Memory % (now)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current memory usage % on lion. inputs.mem used_percent on Windows
//   includes file cache. ML inference workloads can spike this fast;
//   sustained >85% warrants checking which model is loaded.
//
// ENTITY
//   bucket=systems, _measurement=mem, _field=used_percent, machine=lion
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mem")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Memory")
