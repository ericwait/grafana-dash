// =============================================================================
// PANEL: Lightning -- Trend (Intensifying vs Decaying)
// Category: Glanceable (quick decision-making)
// =============================================================================
// PURPOSE
//   Distinguish "storm approaching" from "storm passing." Compares the rate of
//   strikes over the last 1 hour against the average rate over the last 3
//   hours. Positive value = activity is accelerating; negative = decaying.
//
//   Formula:
//     rate_1hr  = count_last_1_hr            (strikes per hour, last 1h)
//     rate_3hr  = count_last_3_hr / 3        (strikes per hour, last 3h avg)
//     % change  = (rate_1hr - rate_3hr) / rate_3hr * 100
//
//   Guard: if rate_3hr == 0 (no storms in the last 3h), emit 0 -- there is no
//   meaningful trend when the baseline is zero. Combined with the "Strikes
//   Last Hour" stat showing 0, this reads as "all quiet."
//
// WHY REDUCE INSTEAD OF JOIN/PIVOT
//   The two source entities are different time series; their last() records
//   carry different _time values, which makes pivot-on-_time produce two rows
//   with nulls. Reduce collapses them into one record cleanly.
//
// ENTITIES
//   cobham_ln_lightning_count_last_1_hr
//   cobham_ln_lightning_count_last_3_hr
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : percent (%)
//   Decimals       : 0
//   Color mode     : Background
//   Graph mode     : None
//   Text mode      : Value and name
//   Thresholds (Absolute, ascending -- POSITIVE = intensifying = bad):
//     green  : -Infinity   (decaying, < 0%)
//     yellow : 0           (steady, 0-25%)
//     orange : 25          (intensifying, 25-100%)
//     red    : 100         (rapidly intensifying, > 100%)
//   Value mappings (optional, for readability):
//     0 -> "Steady"
//   Field overrides (optional):
//     Add a "+" prefix to positive values via Standard options > Display name
//     pattern, or use Stat > Text size + an icon panel for an arrow.
// =============================================================================

from(bucket: "homeassistant")
  // -2h lookback: both cobham_ln_lightning_count entities update only ~every
  // 30 min, so -10m would often return empty during quiet periods.
  |> range(start: -2h, stop: v.timeRangeStop)
  |> filter(fn: (r) =>
        r["entity_id"] == "cobham_ln_lightning_count_last_1_hr"
     or r["entity_id"] == "cobham_ln_lightning_count_last_3_hr")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  // Collapse the two single-row series into one record via reduce.
  |> group()
  |> reduce(
      identity: {c1: 0.0, c3: 0.0},
      fn: (r, accumulator) => ({
          c1:
            if r.entity_id == "cobham_ln_lightning_count_last_1_hr"
              then float(v: r._value)
              else accumulator.c1,
          c3:
            if r.entity_id == "cobham_ln_lightning_count_last_3_hr"
              then float(v: r._value)
              else accumulator.c3,
      })
  )

  // Compute the % change vs the 3-hour average rate.
  |> map(fn: (r) => {
      rate3 = r.c3 / 3.0
      pct = if rate3 > 0.0 then ((r.c1 - rate3) / rate3) * 100.0 else 0.0
      return {_time: now(), _value: pct}
    })

  |> rename(columns: {_value: "Trend (% delta vs 3hr avg)"})
  |> yield(name: "Lightning Trend")
