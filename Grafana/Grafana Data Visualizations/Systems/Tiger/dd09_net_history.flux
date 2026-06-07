// =============================================================================
// PANEL: Tiger Drill-down -- Network throughput per interface
// Category: Retrospective
// =============================================================================
// PURPOSE
//   rx + tx bytes/sec for each physical uplink on tiger, one line per
//   interface. The SNMP IF-MIB scrape exposes ~40 interfaces including a
//   docker/ovs bridge zoo; we keep only the physical eth0-eth4 NICs (the
//   DS1819+ has 4 onboard plus an add-in 10 GbE). Computed via derivative()
//   over the cumulative byte counters.
//
// ENTITY
//   bucket=systems, _measurement=net, machine=tiger
//   fields bytes_recv, bytes_sent; tag interface (filtered to ^eth)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "net")
  |> filter(fn: (r) => r._field == "bytes_recv" or r._field == "bytes_sent")
  |> filter(fn: (r) => r.machine == "tiger")
  |> filter(fn: (r) => r.interface =~ /^eth[0-9]+$/)
  |> derivative(unit: 1s, nonNegative: true)
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> group(columns: ["interface"])
  |> aggregateWindow(every: v.windowPeriod, fn: sum, createEmpty: false)
  |> keep(columns: ["_time", "_value", "interface"])
  |> rename(columns: {interface: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Network throughput")
