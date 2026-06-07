// KitchenSink: rain so far today (mm -> in)
// cobham_ln_precipitation_today is HA-maintained today total that resets at
// local midnight and only writes on change. Wide lookback + last() returns
// the current running total even after hours of no new rain.
from(bucket: "homeassistant")
  |> range(start: -24h, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_precipitation_today")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()
  |> map(fn: (r) => ({r with _value: float(v: r._value) * 0.0393701}))
  |> keep(columns: ["_value"])
  |> yield(name: "Rain Today")
