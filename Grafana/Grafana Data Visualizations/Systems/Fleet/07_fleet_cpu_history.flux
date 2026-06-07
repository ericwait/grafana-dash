// =============================================================================
// PANEL: Fleet -- CPU History (all three machines)
// Category: Retrospective
// =============================================================================
// PURPOSE
//   Time series of CPU usage % across the entire fleet. One line per
//   machine, with bobcat and lion using Telegraf-native usage_active and
//   tiger computing 100 - usage_idle from its SNMP scrape.
//
//   Each per-machine pipeline aggregates over the window injected by
//   Grafana (v.windowPeriod), then a final union() merges them. The
//   set(key:"_field", value:"...") renames the field tag to a friendly
//   machine name so the legend shows "Bobcat" / "Lion" / "Tiger".
//
// GRAFANA PANEL CONFIG
//   Panel type     : Time series
//   Unit           : percent
//   Line width     : 2
//   Fill opacity   : 8
//   Y-axis         : auto (0-100 expected)
//   Legend         : bottom, list
// =============================================================================

bobcat = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_active")
  |> filter(fn: (r) => r.cpu == "cpu-total")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Bobcat")

lion = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_active")
  |> filter(fn: (r) => r.cpu == "cpu-total")
  |> filter(fn: (r) => r.machine == "lion")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Lion")

tiger = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_idle")
  |> filter(fn: (r) => r.machine == "tiger")
  |> map(fn: (r) => ({r with _value: 100.0 - r._value}))
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Tiger")

union(tables: [bobcat, lion, tiger])
  |> group(columns: ["_field"])
  |> yield(name: "Fleet CPU History")
