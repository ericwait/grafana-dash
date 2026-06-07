// =============================================================================
// PROBE 1/5: List every measurement in the homeassistant bucket.
// =============================================================================
// HA writes one measurement per unit class -- "%", "MB", "GiB", "kB/s", "C",
// "s", etc. The list of measurements tells us which unit buckets the system
// metrics will live in, so we know what unit codes to assign in Grafana panels.
//
// HOW TO RUN
//   Grafana -> Explore -> InfluxDB datasource -> Flux mode.
//   Paste this file, run. Time range does not matter (schema function).
// =============================================================================

import "influxdata/influxdb/schema"

schema.measurements(bucket: "homeassistant")
    |> yield(name: "01_all_measurements")
