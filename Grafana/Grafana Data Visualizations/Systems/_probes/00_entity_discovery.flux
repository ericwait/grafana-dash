// =============================================================================
// PROBE: Systems -- entity discovery for Bobcat / Lion / Tiger
// =============================================================================
// PURPOSE
//   Inventory what Home Assistant is actually writing to InfluxDB for the
//   three machines BEFORE we write any panel queries. We do not yet know:
//     - which measurements (HA writes one per unit class: %, MB, etc.)
//     - whether the host is encoded in the entity_id (sensor.bobcat_*)
//       or in a separate tag (host=bobcat, friendly_name=Bobcat ...)
//     - which fields exist per entity (_value, mean, etc.)
//   The probe answers all of the above with five named yields so the user
//   can run it once in Grafana Explore and read off the results.
//
// HOW TO RUN
//   1. Grafana -> Explore -> InfluxDB datasource -> Flux mode.
//   2. Paste this entire file. Set time range to "Last 1 hour" (probes 2-5).
//   3. Each yield becomes its own result tab.
//   4. Copy the tabs you care about and paste back into chat -- we will use
//      them to write systems_entities.md and the first panel queries.
//
// NOTES
//   - ASCII-only (Grafana 12 rejects Unicode in embedded Flux).
//   - Lookback is 1 hour; system metrics update every 10-60s so this is
//     plenty to surface everything currently reporting.
//   - Adjust MACHINES below if the user calls them something other than
//     bobcat / lion / tiger in HA (case-insensitive substring match).
// =============================================================================

import "influxdata/influxdb/schema"
import "strings"

// -------------------------------------------------------------------------
// PROBE 1: List every measurement in the bucket.
//   Measurements in HAs influxdb integration are named after units -- "%",
//   "MB", "GiB", "kB/s", "C", etc. -- so this tells us which unit classes
//   the system metrics will live under.
// -------------------------------------------------------------------------
schema.measurements(bucket: "homeassistant")
    |> yield(name: "01_all_measurements")


// -------------------------------------------------------------------------
// PROBE 2: List entity_id tag values that look like our three machines.
//   Substring match is case-insensitive (lowercased on both sides). If the
//   machines are called something else in HA, edit the substr list below.
// -------------------------------------------------------------------------
schema.tagValues(bucket: "homeassistant", tag: "entity_id")
    |> map(fn: (r) => ({r with lower: strings.toLower(v: r._value)}))
    |> filter(fn: (r) =>
        strings.containsStr(v: r.lower, substr: "bobcat") or
        strings.containsStr(v: r.lower, substr: "lion") or
        strings.containsStr(v: r.lower, substr: "tiger"))
    |> drop(columns: ["lower"])
    |> yield(name: "02_machine_entity_ids")


// -------------------------------------------------------------------------
// PROBE 3: Every tag key on points written in the last hour.
//   We are hunting for a "host" / "hostname" / "friendly_name" tag that
//   would let us group by machine instead of substring-matching entity_id.
// -------------------------------------------------------------------------
schema.tagKeys(bucket: "homeassistant", start: -1h)
    |> yield(name: "03_all_tag_keys")


// -------------------------------------------------------------------------
// PROBE 4: For each machine substring, count points and list the unique
//   measurement+field pairs that showed up in the last hour. This tells us
//   what is actually being written for each host (CPU%, mem MB, disk GiB,
//   network kB/s, uptime s, ...).
// -------------------------------------------------------------------------
from(bucket: "homeassistant")
    |> range(start: -1h)
    |> filter(fn: (r) =>
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "bobcat") or
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "lion") or
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "tiger"))
    |> keep(columns: ["entity_id", "_measurement", "_field"])
    |> group(columns: ["entity_id", "_measurement", "_field"])
    |> count()
    |> yield(name: "04_entity_measurement_field_counts")


// -------------------------------------------------------------------------
// PROBE 5: Most recent value for every machine entity -- proves the data
//   is fresh and surfaces a sample value so we can sanity-check units.
// -------------------------------------------------------------------------
from(bucket: "homeassistant")
    |> range(start: -1h)
    |> filter(fn: (r) =>
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "bobcat") or
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "lion") or
        strings.containsStr(v: strings.toLower(v: r.entity_id), substr: "tiger"))
    |> filter(fn: (r) => r._field == "value")
    |> keep(columns: ["entity_id", "_measurement", "_time", "_value"])
    |> group(columns: ["entity_id", "_measurement"])
    |> last()
    |> yield(name: "05_latest_values_per_entity")
