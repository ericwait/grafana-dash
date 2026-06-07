// =============================================================================
// PANEL: Fleet -- Tiger CPU %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current CPU usage % on tiger. Tiger comes via SNMP from bobcat
//   (Systems/Tiger/tiger_snmp.conf), and UCD-SNMP-MIB does NOT publish a
//   composite usage_active field. It does publish usage_idle, so we compute
//   active = 100 - idle.
//
//   The processors.converter block in tiger_snmp.conf already forces
//   usage_idle from INTEGER to FLOAT to match the bobcat and lion native
//   schema, so the (100.0 - r._value) arithmetic produces a float.
//
// ENTITY
//   bucket=systems, _measurement=cpu, _field=usage_idle, machine=tiger
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : percent
//   Decimals       : 1
//   Thresholds     : green / yellow >50 / orange >75 / red >90
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_idle")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> map(fn: (r) => ({r with _value: 100.0 - r._value}))
  |> keep(columns: ["_value"])
  |> yield(name: "Tiger CPU")
