// KitchenSink now-tile: Gust
from(bucket: "homeassistant")
  |> range(start: -10m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_wind_gust")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Gust")
