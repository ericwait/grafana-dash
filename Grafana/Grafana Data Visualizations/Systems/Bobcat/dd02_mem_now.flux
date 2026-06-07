// =============================================================================
// PANEL: Bobcat Drill-down -- Memory % (now)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current memory usage % on bobcat. inputs.mem on macOS emits
//   used_percent directly (file cache counts as used, so high is normal).
//
// ENTITY
//   bucket=systems, _measurement=mem, _field=used_percent, machine=bobcat
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mem")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Memory")
