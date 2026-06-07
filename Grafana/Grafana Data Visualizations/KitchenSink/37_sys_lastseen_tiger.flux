// KitchenSink: Tiger last-seen (seconds since last write)
from(bucket: "systems")
  |> range(start: -10m)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> map(fn: (r) => ({
      _time: r._time,
      _value: float(v: int(v: now()) - int(v: r._time)) / 1000000000.0,
  }))
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "Tiger"})
  |> set(key: "_field", value: "Tiger")
  |> yield(name: "Tiger Last Seen")
