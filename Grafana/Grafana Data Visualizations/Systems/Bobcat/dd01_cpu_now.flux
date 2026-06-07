// =============================================================================
// PANEL: Bobcat Drill-down -- CPU % (now)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current CPU usage % on bobcat. inputs.cpu emits per-CPU plus a
//   cpu-total row; we keep the total only.
//
// ENTITY
//   bucket=systems, _measurement=cpu, _field=usage_active,
//   machine=bobcat, cpu=cpu-total
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_active")
  |> filter(fn: (r) => r.cpu == "cpu-total")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "CPU")
