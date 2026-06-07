// =============================================================================
// PANEL: Lion Drill-down -- CPU % (now)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current CPU usage % on lion (Alienware x17 R1, Windows 11). inputs.cpu
//   emits per-core plus a cpu-total row; we keep the total only. Steady
//   highs are normal during ML inference or Steam; sustained spikes warrant
//   a look at thermals.
//
// ENTITY
//   bucket=systems, _measurement=cpu, _field=usage_active,
//   machine=lion, cpu=cpu-total
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_active")
  |> filter(fn: (r) => r.cpu == "cpu-total")
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "CPU")
