// =============================================================================
// PANEL: Bobcat Drill-down -- Swap used % (now)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current swap utilization on bobcat. Unlike file-cache-inflated RAM%,
//   active swap is a genuine memory-pressure signal -- anything sustained
//   above a few percent means the working set exceeds physical RAM.
//
// ENTITY
//   bucket=systems, _measurement=swap, _field=used_percent, machine=bobcat
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "swap")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Swap")
