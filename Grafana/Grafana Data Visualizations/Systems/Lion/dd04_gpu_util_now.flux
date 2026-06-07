// =============================================================================
// PANEL: Lion Drill-down -- GPU utilization (now)
// Category: Glanceable (bespoke -- GPU)
// =============================================================================
// PURPOSE
//   Current GPU compute utilization % on lion (nvidia_smi utilization_gpu).
//   This is the SM/compute busy fraction -- the single best "is the GPU
//   working" glance. VRAM occupancy and memory-controller utilization are
//   tracked separately below.
//
// ENTITY
//   bucket=systems, _measurement=nvidia_smi, _field=utilization_gpu,
//   machine=lion
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "nvidia_smi")
  |> filter(fn: (r) => r._field == "utilization_gpu")
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "GPU util")
