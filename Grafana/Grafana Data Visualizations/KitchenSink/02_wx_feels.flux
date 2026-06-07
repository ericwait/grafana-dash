// KitchenSink now-tile: Feels Like
from(bucket: "homeassistant")
  |> range(start: -15m, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_feels_like")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Feels Like")
