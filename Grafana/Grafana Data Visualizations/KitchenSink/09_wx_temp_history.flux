// KitchenSink: outdoor temp / feels-like / dew point, smoothed
smooth_n = 5
start_ns  = int(v: v.timeRangeStart)
window_ns = int(v: v.windowPeriod)
ma_buffer_ns   = window_ns * smooth_n
seed_buffer_ns = int(v: 2m)
queryStart = time(v: start_ns - ma_buffer_ns - seed_buffer_ns)
from(bucket: "homeassistant")
  |> range(start: queryStart, stop: v.timeRangeStop)
  |> filter(fn: (r) =>
        r["entity_id"] == "tempest_temperature"
     or r["entity_id"] == "tempest_feels_like"
     or r["entity_id"] == "tempest_dew_point")
  |> filter(fn: (r) => r["_field"] == "value")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: true)
  |> fill(usePrevious: true)
  |> movingAverage(n: smooth_n)
  |> filter(fn: (r) => r["_time"] >= v.timeRangeStart)
  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {
      tempest_temperature: "Temp",
      tempest_feels_like: "Feels like",
      tempest_dew_point: "Dew point",
    })
  |> yield(name: "Temperature History")
