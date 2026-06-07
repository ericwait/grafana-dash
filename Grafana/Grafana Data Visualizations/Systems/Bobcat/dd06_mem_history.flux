// =============================================================================
// PANEL: Bobcat Drill-down -- Memory & swap history
// Category: Retrospective
// =============================================================================
// PURPOSE
//   RAM used % and swap used % on one axis over the time range. RAM% on
//   macOS rides high (file cache); the value to watch is whether swap
//   climbs alongside it -- that is the genuine pressure signal.
//
// ENTITY
//   bucket=systems, machine=bobcat
//   mem.used_percent, swap.used_percent
// =============================================================================

ram = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mem")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "RAM used")

swap = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "swap")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Swap used")

union(tables: [ram, swap])
  |> group(columns: ["_field"])
  |> yield(name: "Memory history")
