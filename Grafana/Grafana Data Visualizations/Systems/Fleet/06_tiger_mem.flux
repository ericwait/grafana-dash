// =============================================================================
// PANEL: Fleet -- Tiger Memory %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current memory usage % on tiger. Tiger comes via SNMP (UCD-SNMP-MIB),
//   which publishes raw fields but NOT used_percent.
//
//   IMPORTANT: UCD-SNMP-MIB::memAvailReal is FREE memory, not Linux-modern
//   AVAILABLE memory. The first naive formula ((total - available) / total)
//   treats buffer + cached as USED and overstates utilization (~60% vs the
//   true ~15% that DSM Resource Monitor shows).
//
//   Correct formula treats buffer + cached as reclaimable (which they are
//   in Linux memory accounting):
//
//     used_percent = (total - free - buffer - cached) / total * 100
//
//   This matches the DSM Resource Monitor "Utilization" field
//   (Reserved + Used / Total).
//
//   SNMP returns these as INTEGER kibibytes; cast to float for arithmetic
//   so the result is float (matches the bobcat and lion used_percent type).
//
// ENTITY
//   bucket=systems, _measurement=mem, machine=tiger
//   _field in {total_kib, available_kib, buffered_kib, cached_kib}
//   (available_kib here is UCD-SNMP-MIB::memAvailReal, i.e. raw free RAM)
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : percent
//   Decimals       : 1
//   Thresholds     : green / yellow >70 / orange >85 / red >95
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mem")
  |> filter(fn: (r) =>
      r._field == "total_kib"
      or r._field == "available_kib"
      or r._field == "buffered_kib"
      or r._field == "cached_kib"
  )
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> pivot(rowKey: ["_time"], columnKey: ["_field"], valueColumn: "_value")
  |> map(fn: (r) => ({
      _time: r._time,
      _value:
          (
              float(v: r.total_kib)
              - float(v: r.available_kib)
              - float(v: r.buffered_kib)
              - float(v: r.cached_kib)
          )
          / float(v: r.total_kib)
          * 100.0,
  }))
  |> keep(columns: ["_value"])
  |> yield(name: "Tiger Memory")
