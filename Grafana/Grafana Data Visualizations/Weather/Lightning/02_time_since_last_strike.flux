// =============================================================================
// PANEL: Lightning -- Time Since Last Strike
// Category: Glanceable (quick decision-making)
// =============================================================================
// PURPOSE
//   Show how long ago the most recent lightning strike was detected. Combined
//   with the distance stat, this answers "is this an active threat?" The
//   30-minute mark is the canonical NOAA "all-clear" boundary.
//
// IMPLEMENTATION NOTE
//   Rather than parse the `cobham_ln_lightning_last_strike` timestamp entity
//   (whose _value shape in InfluxDB is unverified -- likely an ISO string), we
//   use the _time of the most recent record from cobham_ln_lightning_last_distance
//   as a proxy. Every strike updates the distance entity, so its newest _time
//   = time of last strike. This avoids timestamp-string parsing entirely.
//
//   Caveat: the cloud API publishes strike updates with some lag versus the
//   local UDP feed, so "Time Since Last Strike" reads roughly the API push
//   delay (typically < 1 min, possibly more) high compared to reality.
//
// WHY NO SMOOTHING / BUFFER WINDOW
//   "Right now" stat -- see notes in 01_distance_to_last_strike.flux.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : Time / seconds (s)   -- Grafana will auto-format to m/h
//   Decimals       : 0
//   Color mode     : Background
//   Graph mode     : None
//   Text mode      : Value and name
//   Thresholds (Absolute, ascending -- LONGER since last strike = SAFER):
//     red    : -Infinity   (just struck, < 600 s = 10 min)
//     orange : 600         (10-30 min)
//     green  : 1800        (> 30 min, all-clear per NOAA)
//   Value mappings:
//     null / no data -> "No recent strike"
// =============================================================================

from(bucket: "homeassistant")
  |> range(start: -7d, stop: v.timeRangeStop)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_lightning_last_distance")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()

  // Ungroup BEFORE map so the new record shape ({_time, _value}) is allowed
  // -- map cannot drop columns that are part of a non-empty group key.
  |> group()

  // Convert "time of last strike record" -> "seconds since that record"
  // int(v: <time>) returns nanoseconds since epoch.
  |> map(fn: (r) => ({
      _time: now(),
      _value: float(v: int(v: now()) - int(v: r._time)) / 1000000000.0
    }))

  |> rename(columns: {_value: "Seconds Since Last Strike"})
  |> yield(name: "Time Since Last Strike")
