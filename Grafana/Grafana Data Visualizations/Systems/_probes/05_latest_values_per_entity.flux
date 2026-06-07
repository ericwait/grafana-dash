// =============================================================================
// PROBE 5/5: Latest value per (entity, measurement) in the last hour.
// =============================================================================
// Surfaces a sample value for every machine entity so we can:
//   - confirm the data is fresh
//   - eyeball units (is "23.4" deg C, percent, or something else?)
//   - spot entities that should be numeric but are strings
//
// HOW TO RUN
//   Grafana -> Explore -> InfluxDB datasource -> Flux mode.
//   Window is -7d so we catch machines that only write when active (Bobcat
//   the Mac, Lion the Windows PC). Tiger the NAS reports continuously.
// =============================================================================

import "strings"

from(bucket: "homeassistant")
    |> range(start: -7d)
    |> filter(fn: (r) =>
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "bobcat") or
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "lion") or
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "tiger"))
    |> filter(fn: (r) => r._field == "value")
    |> keep(columns: ["entity_id", "_measurement", "_time", "_value"])
    |> group(columns: ["entity_id", "_measurement"])
    |> last()
    |> yield(name: "05_latest_values_per_entity")
