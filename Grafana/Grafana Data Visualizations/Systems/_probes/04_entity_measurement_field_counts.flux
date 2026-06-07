// =============================================================================
// PROBE 4/5: Per-(entity, measurement, field) point counts in the last hour.
// =============================================================================
// For every machine entity, list the (_measurement, _field) pairs it writes
// and how many points landed in the last hour. This tells us:
//   - which fields exist (most HA series use "value", some carry "mean" too)
//   - which entities are stale / silent
//   - the unit-class measurement each entity belongs to
//
// HOW TO RUN
//   Grafana -> Explore -> InfluxDB datasource -> Flux mode.
//   Window is -7d so we catch machines that only write when active (Bobcat
//   the Mac, Lion the Windows PC). Tiger the NAS reports every ~15 min.
// =============================================================================

import "strings"

from(bucket: "homeassistant")
    |> range(start: -7d)
    |> filter(fn: (r) =>
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "bobcat") or
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "lion") or
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "tiger"))
    // Partition by the columns we want one row per. Do NOT drop _value
    // first -- count() counts the _value column by default, and dropping
    // it triggers a "column _value does not exist" error at execution.
    |> group(columns: ["entity_id", "_measurement", "_field"])
    |> count()
    |> yield(name: "04_entity_measurement_field_counts")
