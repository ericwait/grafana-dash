// KitchenSink: Bobcat last-seen (seconds since last write)
from(bucket: "systems")
  |> range(start: -10m)
  |> filter(fn: (r) => r._measurement == "internal_agent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> last()
  |> map(fn: (r) => ({
      _time: r._time,
      _value: float(v: int(v: now()) - int(v: r._time)) / 1000000000.0,
  }))
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "Bobcat"})
  |> set(key: "_field", value: "Bobcat")
  |> yield(name: "Bobcat Last Seen")
