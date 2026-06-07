// =============================================================================
// PANEL: Lion Drill-down -- Network throughput per interface
// Category: Retrospective
// =============================================================================
// PURPOSE
//   rx + tx bytes/sec for each interface on lion, one line per interface
//   (lion has a single "Ethernet" NIC). Computed from the cumulative
//   bytes_recv/bytes_sent counters via derivative().
//
// ENTITY
//   bucket=systems, _measurement=net, machine=lion
//   fields bytes_recv, bytes_sent; tag interface
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "net")
  |> filter(fn: (r) => r._field == "bytes_recv" or r._field == "bytes_sent")
  |> filter(fn: (r) => r.machine == "lion")
  |> derivative(unit: 1s, nonNegative: true)
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> group(columns: ["interface"])
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> keep(columns: ["_time", "_value", "interface"])
  |> rename(columns: {interface: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Network throughput")
