// =============================================================================
// PANEL: Lion Drill-down -- Memory & pagefile history
// Category: Retrospective
// =============================================================================
// PURPOSE
//   RAM used % and pagefile (swap) used % on one axis over the time range.
//   On Windows the pagefile climbing alongside RAM is the genuine
//   memory-pressure signal.
//
// ENTITY
//   bucket=systems, machine=lion
//   mem.used_percent, swap.used_percent
// =============================================================================

ram = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mem")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "lion")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "RAM used")

swap = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "swap")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "lion")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Pagefile used")

union(tables: [ram, swap])
  |> group(columns: ["_field"])
  |> yield(name: "Memory history")
