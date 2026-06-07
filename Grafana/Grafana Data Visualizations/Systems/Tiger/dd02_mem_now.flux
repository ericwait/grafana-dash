// =============================================================================
// PANEL: Tiger Drill-down -- Memory % (now)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current genuine memory usage % on tiger. DSM does aggressive buffer/
//   cache, so we subtract buffered + cached (not just available) from total
//   to get real working-set usage: (total - available - buffered - cached)
//   / total. Values in the 50-70% range during normal operation are normal.
//
// ENTITY
//   bucket=systems, _measurement=mem, machine=tiger
//   fields: total_kib, available_kib, buffered_kib, cached_kib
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
  |> yield(name: "Memory")
