// =============================================================================
// PANEL: Lion Drill-down -- CPU breakdown history
// Category: Retrospective
// =============================================================================
// PURPOSE
//   cpu-total usage split into User / System over the time range, so a busy
//   box reads as userland-hot vs kernel/IO-hot. Idle is omitted -- it is
//   just 100 - user - system and only clutters the panel. Each mode renamed
//   to a friendly legend label.
//
// ENTITY
//   bucket=systems, _measurement=cpu, machine=lion, cpu=cpu-total
//   fields: usage_user, usage_system
// =============================================================================

base = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r.cpu == "cpu-total")
  |> filter(fn: (r) => r.machine == "lion")

user = base
  |> filter(fn: (r) => r._field == "usage_user")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "User")

system = base
  |> filter(fn: (r) => r._field == "usage_system")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "System")

union(tables: [user, system])
  |> group(columns: ["_field"])
  |> yield(name: "CPU breakdown")
