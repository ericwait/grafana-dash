// =============================================================================
// PANEL: Lion Drill-down -- GPU clocks
// Category: Retrospective (bespoke -- GPU)
// =============================================================================
// PURPOSE
//   Current GPU clock domains (MHz) over the time range: graphics, SM, and
//   memory. Clocks dropping under sustained load while temperature is high
//   is the signature of thermal throttling.
//
// ENTITY
//   bucket=systems, _measurement=nvidia_smi, machine=lion
//   fields: clocks_current_graphics, clocks_current_sm, clocks_current_memory
// =============================================================================

base = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "nvidia_smi")
  |> filter(fn: (r) => r.machine == "lion")

graphics = base
  |> filter(fn: (r) => r._field == "clocks_current_graphics")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Graphics")

sm = base
  |> filter(fn: (r) => r._field == "clocks_current_sm")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "SM")

memory = base
  |> filter(fn: (r) => r._field == "clocks_current_memory")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Memory")

union(tables: [graphics, sm, memory])
  |> group(columns: ["_field"])
  |> yield(name: "GPU clocks")
