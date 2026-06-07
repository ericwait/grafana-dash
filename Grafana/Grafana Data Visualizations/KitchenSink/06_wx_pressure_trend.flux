// KitchenSink: 3h barometric trend (storm watch)
from(bucket: "homeassistant")
  |> range(start: -3h, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_air_pressure")
  |> filter(fn: (r) => r["_field"] == "value")
  |> sort(columns: ["_time"], desc: false)
  |> group()
  |> reduce(
      identity: {first_val: 0.0, last_val: 0.0, seen: false},
      fn: (r, accumulator) => ({
          first_val:
            if accumulator.seen
              then accumulator.first_val
              else float(v: r._value),
          last_val: float(v: r._value),
          seen: true,
      })
  )
  |> map(fn: (r) => ({
      _time: now(),
      _value: if r.seen then r.last_val - r.first_val else 0.0,
    }))
  |> keep(columns: ["_value"])
  |> yield(name: "Pressure 3h Trend")
