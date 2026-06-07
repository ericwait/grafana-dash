// KitchenSink now-tile: Pressure
from(bucket: "homeassistant")
  |> range(start: -10m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_air_pressure")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Pressure")
