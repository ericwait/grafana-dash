// =============================================================================
// PANEL: Tiger Drill-down -- CPU % (now)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current CPU usage % on tiger (Synology DS1819+, scraped via SNMP from
//   bobcat). UCD-SNMP-MIB publishes usage_idle but not usage_active, so we
//   compute 100 - idle. Anything sustained >25% on a Synology is unusual
//   and worth checking what is running.
//
// ENTITY
//   bucket=systems, _measurement=cpu, _field=usage_idle, machine=tiger
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_idle")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> map(fn: (r) => ({r with _value: 100.0 - r._value}))
  |> keep(columns: ["_value"])
  |> yield(name: "CPU")
