// KitchenSink now-tile: Temperature
from(bucket: "homeassistant")
  |> range(start: -15m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_temperature")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Temperature")
