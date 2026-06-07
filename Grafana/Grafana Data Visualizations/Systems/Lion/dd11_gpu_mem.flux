// =============================================================================
// PANEL: Lion Drill-down -- GPU VRAM used %
// Category: Retrospective (bespoke -- GPU)
// =============================================================================
// PURPOSE
//   VRAM occupancy over the time range, as a percentage of total. nvidia_smi
//   reports memory in MiB; the memory_used field is unreliable on this
//   driver (often reads 0), so we compute used = total - free and express
//   it as a percent of total. Watch this against the 16384 MiB ceiling of
//   the RTX 3080 Laptop when loading large models.
//
// ENTITY
//   bucket=systems, _measurement=nvidia_smi, machine=lion
//   fields: memory_total, memory_free (both MiB)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "nvidia_smi")
  |> filter(fn: (r) => r._field == "memory_total" or r._field == "memory_free")
  |> filter(fn: (r) => r.machine == "lion")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> pivot(rowKey: ["_time"], columnKey: ["_field"], valueColumn: "_value")
  |> map(fn: (r) => ({
      _time: r._time,
      _value: (r.memory_total - r.memory_free) / r.memory_total * 100.0,
  }))
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "VRAM used")
  |> group(columns: ["_field"])
  |> yield(name: "VRAM used")
