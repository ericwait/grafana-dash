// =============================================================================
// PANEL: Wind -- Wind Rose (Direction Frequency)
// Category: Glanceable + retrospective
// =============================================================================
// PURPOSE
//   Polar histogram of wind direction frequency, binned by speed. Reveals at
//   a glance both the current direction (newest data) and the recent pattern
//   (where the wind has been coming from). Bigger time ranges turn this into
//   a climatology view of prevailing winds.
//
// PLUGIN
//   Operato Windrose -- consumes one query returning a table with three
//   columns: _time, wind_speed, wind_direction. The plugin builds the polar
//   histogram client-side from those values.
//
//   IMPORTANT: the column rename targets MUST be wind_speed and wind_direction.
//   The plugin appears to rely on these specific default names for its
//   bucketing path. Renaming to friendlier names (e.g. "Speed (mph)") causes
//   the chart to render with NaN% in every cell, even when speedField and
//   directionField options are explicitly bound. This was learned the hard
//   way -- do not change.
//
// ENTITIES
//   tempest_wind_speed     -- raw, 2.4s resolution, mph
//   tempest_wind_direction -- raw, 2.6s resolution, degrees
//   Raw entities are used (rather than the _average variants at 60s) so the
//   rose has more samples to bin -- ~25x more data points per minute.
//
// QUERY SHAPE
//   Pull both entities, align them to v.windowPeriod so the speed and
//   direction at the same timestamp are paired, then keep+pivot to a row-per-
//   timestamp table with wind_speed and wind_direction columns.
//
// HONORS DASHBOARD TIME PICKER
//   Unlike the four stat tiles, this panel uses v.timeRangeStart so the user
//   can flip between "last 30 min" (current weather), "last 24h" (todays
//   pattern), and "last 30d" (climatology) without touching the panel query.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Operato Windrose (operato-windrose-panel)
//   speedField     : "wind_speed"
//   directionField : "wind_direction"
//   windSpeedUnit  : "mph"
//   speedBuckets   : [5, 10, 20, 30]  (5 buckets: 0-5, 5-10, 10-20, 20-30, 30+)
//   petalsPer90Deg : 3                 (12 petals total)
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) =>
        r["entity_id"] == "tempest_wind_speed"
     or r["entity_id"] == "tempest_wind_direction")
  |> filter(fn: (r) => r["_field"] == "value")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)

  // keep keeps the group key clean for the plugins downstream lookup; using
  // drop+group can leave the data frame in a state where the plugin labels
  // the fields differently and the bucketing math collapses to NaN.
  |> keep(columns: ["_time", "entity_id", "_value"])

  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")

  // Column names are mandated by the plugin -- see header.
  |> rename(columns: {
      "tempest_wind_speed": "wind_speed",
      "tempest_wind_direction": "wind_direction",
    })
