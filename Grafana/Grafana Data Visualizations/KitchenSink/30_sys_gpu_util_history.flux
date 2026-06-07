// KitchenSink: Lion GPU utilization by engine
base = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "nvidia_smi")
  |> filter(fn: (r) => r.machine == "lion")
compute = base
  |> filter(fn: (r) => r._field == "utilization_gpu")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Compute")
memctl = base
  |> filter(fn: (r) => r._field == "utilization_memory")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Memory ctrl")
encoder = base
  |> filter(fn: (r) => r._field == "utilization_encoder")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Encoder")
decoder = base
  |> filter(fn: (r) => r._field == "utilization_decoder")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value"])
  |> set(key: "_field", value: "Decoder")
union(tables: [compute, memctl, encoder, decoder])
  |> group(columns: ["_field"])
  |> yield(name: "GPU utilization")
