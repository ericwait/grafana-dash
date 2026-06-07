// =============================================================================
// PANEL: Fleet -- Tiger Disk %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current /volume1 (the main RAID volume) usage % on tiger. Tiger comes
//   via SNMP from bobcat, and HOST-RESOURCES-MIB publishes hrStorageSize
//   and hrStorageUsed in allocation units. We compute used% as
//   used_blocks / size_blocks * 100.
//
// ENTITY
//   bucket=systems, _measurement=disk, machine=tiger, path=/volume1
//   fields used: size_blocks, used_blocks
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : percent
//   Decimals       : 1
//   Thresholds     : green / yellow >70 / orange >85 / red >95
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "disk")
  |> filter(fn: (r) => r._field == "size_blocks" or r._field == "used_blocks")
  |> filter(fn: (r) => r.machine == "tiger")
  |> filter(fn: (r) => r.path == "/volume1")
  |> last()
  |> pivot(rowKey: ["_time"], columnKey: ["_field"], valueColumn: "_value")
  |> map(fn: (r) => ({
      _time: r._time,
      _value: float(v: r.used_blocks) / float(v: r.size_blocks) * 100.0,
  }))
  |> keep(columns: ["_value"])
  |> yield(name: "Tiger Disk")
