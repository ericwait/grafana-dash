// =============================================================================
// PANEL: Lion Drill-down -- GPU temperature (now)
// Category: Glanceable (bespoke -- GPU)
// =============================================================================
// PURPOSE
//   Current GPU die temperature on lion (NVIDIA RTX 3080 Laptop) from
//   nvidia_smi. The RTX 30-series laptop parts throttle around 87 C; a
//   sustained climb toward that is the headline thermal signal.
//
// ENTITY
//   bucket=systems, _measurement=nvidia_smi, _field=temperature_gpu,
//   machine=lion
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "nvidia_smi")
  |> filter(fn: (r) => r._field == "temperature_gpu")
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "GPU temp")
