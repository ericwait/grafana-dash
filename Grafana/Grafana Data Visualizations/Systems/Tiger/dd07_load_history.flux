// =============================================================================
// PANEL: Tiger Drill-down -- Load average
// Category: Retrospective (bespoke -- Synology)
// =============================================================================
// PURPOSE
//   1 / 5 / 15-minute load average over the time range (UCD-SNMP-MIB
//   laLoad). On the 8-core DS1819+, sustained load above ~8 means the CPU
//   run queue is saturated -- a better saturation signal than CPU% alone
//   because it captures IO wait from the disk array.
//
// ENTITY
//   bucket=systems, _measurement=system, machine=tiger
//   fields: load1, load5, load15
// =============================================================================

base = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "system")
  |> filter(fn: (r) => r.machine == "tiger")

load1 = base
  |> filter(fn: (r) => r._field == "load1")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "1 min")

load5 = base
  |> filter(fn: (r) => r._field == "load5")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "5 min")

load15 = base
  |> filter(fn: (r) => r._field == "load15")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "15 min")

union(tables: [load1, load5, load15])
  |> group(columns: ["_field"])
  |> yield(name: "Load average")
