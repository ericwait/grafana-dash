// =============================================================================
// PANEL: Wind -- Gust Spread (Turbulence Indicator)
// Category: Glanceable (quick decision-making)
// =============================================================================
// PURPOSE
//   The spread between gust and lull (max - min) over the last minute. A small
//   spread means steady wind; a large spread means turbulent, hard-to-predict
//   gusts. Useful for activities sensitive to gust variability (sailing,
//   flying, anything with a kite or canopy).
//
//   Formula:
//     spread = gust - lull
//
// WHY REDUCE INSTEAD OF JOIN/PIVOT
//   The two source entities are different series; their last() records carry
//   different _time values, which makes pivot-on-_time produce two rows with
//   nulls. Reduce collapses them into one record cleanly. Same pattern as the
//   lightning trend panel.
//
// ENTITIES
//   tempest_wind_gust  -- 1-min max
//   tempest_wind_lull  -- 1-min min
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : velocity / miles per hour (mph)
//   Decimals       : 1
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds (Absolute, ascending -- larger spread = more turbulent):
//     green  : -Infinity   (steady, < 5 mph spread)
//     yellow : 5           (light gusts, 5-10 mph)
//     orange : 10          (gusty, 10-20 mph)
//     red    : 20          (turbulent, > 20 mph spread)
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -10m, stop: v.timeRangeStop)
  |> filter(fn: (r) =>
        r["entity_id"] == "tempest_wind_gust"
     or r["entity_id"] == "tempest_wind_lull")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  // Collapse the two single-row series into one record via reduce.
  |> group()
  |> reduce(
      identity: {gust: 0.0, lull: 0.0},
      fn: (r, accumulator) => ({
          gust:
            if r.entity_id == "tempest_wind_gust"
              then float(v: r._value)
              else accumulator.gust,
          lull:
            if r.entity_id == "tempest_wind_lull"
              then float(v: r._value)
              else accumulator.lull,
      })
  )

  // Compute the spread (mph).
  |> map(fn: (r) => ({_time: now(), _value: r.gust - r.lull}))

  |> rename(columns: {_value: "Gust Spread (mph)"})
  |> yield(name: "Wind Gust Spread")
