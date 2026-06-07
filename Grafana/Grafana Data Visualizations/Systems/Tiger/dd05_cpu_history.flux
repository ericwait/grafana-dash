// =============================================================================
// PANEL: Tiger Drill-down -- CPU history
// Category: Retrospective
// =============================================================================
// PURPOSE
//   CPU usage % over the time range, computed as 100 - usage_idle from the
//   SNMP UCD-SNMP-MIB scrape (no usage_active is published). One line.
//
// ENTITY
//   bucket=systems, _measurement=cpu, _field=usage_idle, machine=tiger
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_idle")
  |> filter(fn: (r) => r.machine == "tiger")
  |> map(fn: (r) => ({r with _value: 100.0 - r._value}))
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "CPU")
  |> group(columns: ["_field"])
  |> yield(name: "CPU history")
