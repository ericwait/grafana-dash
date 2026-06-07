// =============================================================================
// PANEL: Bobcat Drill-down -- Network throughput per interface
// Category: Retrospective
// =============================================================================
// PURPOSE
//   rx + tx bytes/sec for each physical interface on bobcat, one line per
//   interface. inputs.net is filtered to en* on bobcat, so this surfaces
//   the 10 Gbit NIC plus any other en* devices separately rather than
//   summing them. Computed from the cumulative bytes_recv/bytes_sent
//   counters via derivative().
//
// ENTITY
//   bucket=systems, _measurement=net, machine=bobcat
//   fields bytes_recv, bytes_sent; tag interface (one line per NIC)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "net")
  |> filter(fn: (r) => r._field == "bytes_recv" or r._field == "bytes_sent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> derivative(unit: 1s, nonNegative: true)
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> group(columns: ["interface"])
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> keep(columns: ["_time", "_value", "interface"])
  |> rename(columns: {interface: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Network throughput")
