// KitchenSink now-tile: Rain Intensity
// Wide lookback: this entity records-on-change, so when it is dry the last
// recorded value (0) is still the current truth -- a narrow window would
// return "No data" on a clear day. last() always yields the live intensity.
from(bucket: "homeassistant")
  |> range(start: -24h, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_precipitation_intensity")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Rain Intensity")
