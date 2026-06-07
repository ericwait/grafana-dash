// KitchenSink now-tile: Wind
from(bucket: "homeassistant")
  |> range(start: -10m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_wind_speed_average")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Wind")
