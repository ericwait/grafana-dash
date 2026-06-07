// =============================================================================
// PANEL: Atmospheric -- 3-Hour Pressure Trend
// Category: Glanceable (storm prediction)
// =============================================================================
// PURPOSE
//   Difference between the current pressure and the pressure 3 hours ago,
//   in inHg. This is the classic sailors-rule storm-watch metric:
//
//     |delta| < 0.03 inHg over 3h  -> steady, fair conditions continue
//     -0.09 < delta < -0.03         -> slow fall, mild weather change
//     -0.15 < delta < -0.09         -> moderate fall, storm in 12-24h
//     delta < -0.15                 -> rapid fall, severe storm imminent
//     delta > +0.03                 -> rising, weather improving
//
//   Conversion: 1 hPa per 3h is approximately 0.03 inHg per 3h.
//
// NEW PATTERN: FIRST-TO-LAST REDUCE
//   Flux does not have a built-in "value now minus value N hours ago" function
//   that gives a clean single-row output. We use reduce to walk the 3h range
//   in time order, capturing the first value seen and updating the last value
//   on every record. After reduce, one map step computes the delta.
//
//   This pattern is reusable for any "trend over N hours" stat in the library.
//
// ENTITY
//   tempest_air_pressure (inHg, ~70s resolution -- gives ~150 samples in 3h)
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : pressure / inches of mercury (inhg)
//   Decimals       : 3
//   Color mode     : Background
//   Graph mode     : None
//   Thresholds (Absolute, ascending -- more negative delta = worse):
//     red    : -Infinity   (very rapid fall, < -0.15 inHg / 3h)
//     orange : -0.15       (rapid fall)
//     yellow : -0.09       (moderate fall)
//     green  : -0.03       (steady or rising)
//   Optional value mappings:
//     ranges around 0 mapped to "Steady" for readability.
//   Optional: a "+" prefix on positive values via display name pattern so
//   rising pressure reads clearly.
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -3h, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "tempest_air_pressure")
  |> filter(fn: (r) => r["_field"] == "value")

  // Ensure chronological order so reduces "first" really is the oldest record.
  |> sort(columns: ["_time"], desc: false)

  // Ungroup so reduce sees one big table.
  |> group()

  // Walk the table once: first_val locks on the first record, last_val updates
  // every iteration. After reduce, the table is one row with both values.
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

  // Compute the delta. Guard against the empty-range case (seen still false)
  // by emitting 0 -- the panel will read "Steady" via value mappings.
  |> map(fn: (r) => ({
      _time: now(),
      _value: if r.seen then r.last_val - r.first_val else 0.0,
    }))

  |> rename(columns: {_value: "3h delta (inHg)"})
  |> yield(name: "Pressure 3h Trend")
