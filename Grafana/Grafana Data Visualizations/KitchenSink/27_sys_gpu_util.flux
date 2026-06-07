// KitchenSink now-tile: GPU Util
from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "nvidia_smi")
  |> filter(fn: (r) => r._field == "utilization_gpu")
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "GPU Util")
