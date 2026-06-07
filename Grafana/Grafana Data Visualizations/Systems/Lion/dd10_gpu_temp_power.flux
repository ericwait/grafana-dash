// =============================================================================
// PANEL: Lion Drill-down -- GPU temperature & power
// Category: Retrospective (bespoke -- GPU)
// =============================================================================
// PURPOSE
//   GPU die temperature (deg C) and board power draw (W) over the time
//   range. Plotted together because they move as a pair under load; the
//   panel puts power on a second (right) Y axis via a field override.
//   Both branches go through aggregateWindow(mean), which coerces the
//   int temperature and float power to float so the union shares a schema.
//
// ENTITY
//   bucket=systems, _measurement=nvidia_smi, machine=lion
//   fields: temperature_gpu (deg C), power_draw (W)
// =============================================================================

base = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "nvidia_smi")
  |> filter(fn: (r) => r.machine == "lion")

temp = base
  |> filter(fn: (r) => r._field == "temperature_gpu")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "GPU temp")

power = base
  |> filter(fn: (r) => r._field == "power_draw")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "GPU power")

union(tables: [temp, power])
  |> group(columns: ["_field"])
  |> yield(name: "GPU temp and power")
