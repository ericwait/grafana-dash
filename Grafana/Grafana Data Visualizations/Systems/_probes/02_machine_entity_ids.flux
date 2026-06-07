// =============================================================================
// PROBE 2/5: Entity IDs that name one of the three machines.
// =============================================================================
// Case-insensitive substring match on entity_id. If a machine uses a different
// name in HA (e.g. "panther" instead of "tiger"), edit the substr list.
//
// HOW TO RUN
//   Grafana -> Explore -> InfluxDB datasource -> Flux mode.
//   Paste this file, run. Time range does not matter (schema function).
// =============================================================================

import "influxdata/influxdb/schema"
import "strings"

schema.tagValues(bucket: "homeassistant", tag: "entity_id")
    |> map(fn: (r) => ({r with lower: strings.toLower(v: r._value)}))
    |> filter(fn: (r) =>
        strings.containsStr(v: r.lower, substr: "bobcat") or
        strings.containsStr(v: r.lower, substr: "lion") or
        strings.containsStr(v: r.lower, substr: "tiger"))
    |> drop(columns: ["lower"])
    |> yield(name: "02_machine_entity_ids")
