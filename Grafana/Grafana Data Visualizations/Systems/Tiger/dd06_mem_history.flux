// =============================================================================
// PANEL: Tiger Drill-down -- Memory history
// Category: Retrospective
// =============================================================================
// PURPOSE
//   Genuine memory usage % over the time range, using the same
//   buffer/cache-excluding formula as the headline tile:
//   (total - available - buffered - cached) / total. Pivoted per window so
//   the four fields line up before the arithmetic.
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
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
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
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Memory used")
  |> group(columns: ["_field"])
  |> yield(name: "Memory history")
