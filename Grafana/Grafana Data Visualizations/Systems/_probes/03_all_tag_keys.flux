// =============================================================================
// PROBE 3/5: Every tag key written in the last hour.
// =============================================================================
// We are hunting for a "host" / "hostname" / "friendly_name" / "device_class"
// tag that lets us group by machine instead of substring-matching entity_id.
// If a host tag exists we will use it as the Grafana template variable.
//
// HOW TO RUN
//   Grafana -> Explore -> InfluxDB datasource -> Flux mode.
//   Time range: "Last 1 hour" or wider.
// =============================================================================

import "influxdata/influxdb/schema"

schema.tagKeys(bucket: "homeassistant", start: -1h)
    |> yield(name: "03_all_tag_keys")
