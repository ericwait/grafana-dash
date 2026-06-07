// =============================================================================
// PANEL: Fleet -- Network Throughput History (all three machines)
// Category: Retrospective
// =============================================================================
// PURPOSE
//   Time series of network throughput across the fleet. One line per
//   machine, showing TOTAL rx+tx bytes/s across all interfaces.
//
//   Telegraf-native inputs.net emits cumulative counters (bytes_recv,
//   bytes_sent). We compute throughput via derivative() in bytes/sec, then
//   sum across interfaces per machine to get a single fleet-level number.
//
//   Bobcat and lion use native Telegraf bytes_recv / bytes_sent fields;
//   tiger uses SNMP-derived bytes_recv / bytes_sent that also live under
//   the `net` measurement (same field names) thanks to consistent
//   tiger_snmp.conf naming. So the same query shape works for all three.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Time series
//   Unit           : Bps (bytes / sec; Grafana auto-formats to KB/s, MB/s)
//   Line width     : 2
//   Fill opacity   : 8
//   Y-axis         : auto (idle ~0, sustained activity ~MB/s, max varies)
//   Legend         : bottom, list
//
// CAVEAT
//   We sum across ALL interfaces per machine, so tiger has docker0 /
//   docker-* bridges adding to its total. If you want only the physical
//   uplink interface, filter on r.interface == "eth0" (tiger) or
//   r.interface =~ /en[0-9]+/ (bobcat) inside each per-machine block.
// =============================================================================

bobcat = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "net")
  |> filter(fn: (r) => r._field == "bytes_recv" or r._field == "bytes_sent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> derivative(unit: 1s, nonNegative: true)
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> group(columns: ["machine"])
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Bobcat")

lion = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "net")
  |> filter(fn: (r) => r._field == "bytes_recv" or r._field == "bytes_sent")
  |> filter(fn: (r) => r.machine == "lion")
  |> derivative(unit: 1s, nonNegative: true)
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> group(columns: ["machine"])
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Lion")

tiger = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "net")
  |> filter(fn: (r) => r._field == "bytes_recv" or r._field == "bytes_sent")
  |> filter(fn: (r) => r.machine == "tiger")
  |> derivative(unit: 1s, nonNegative: true)
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> group(columns: ["machine"])
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Tiger")

union(tables: [bobcat, lion, tiger])
  |> group(columns: ["_field"])
  |> yield(name: "Fleet Network History")
