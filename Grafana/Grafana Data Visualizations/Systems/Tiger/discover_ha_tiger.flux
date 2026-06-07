// =============================================================================
// DISCOVERY: What entries in `homeassistant` bucket are tiger-related?
// =============================================================================
// We want to decommission Tiger's HA bridge (now that SNMP-from-bobcat is
// landing data in `systems`), but first we need to know what's actually
// writing tiger data to `homeassistant`. The Synology DSM integration is
// the usual suspect, but it could also be Glances, a DSM Task Scheduler
// script, or something else.
//
// This query:
//   1. Lists every entity_id matching tiger / synology / drive / volume /
//      memory / cpu_load / network throughput naming patterns
//   2. Groups by (_measurement, entity_id) and counts writes in last 24h
//   3. Sample one row per entity to expose all tags -- the tag values
//      tell us which HA integration is responsible (look for `domain`,
//      `device_class`, `source`, friendly names, etc.)
//
// Run from ynwa:
//   influx query --file Systems/Tiger/discover_ha_tiger.flux --raw \
//       > Systems/Tiger/discover_ha_tiger.csv
//
// Then eyeball the CSV: the entity_ids tell us WHAT, and the tags tell
// us WHO is writing it.
// =============================================================================

// ---- Pass 1: all tiger-related (measurement, entity_id) with counts ----
counts =
    from(bucket: "homeassistant")
        |> range(start: -1d)
        |> filter(fn: (r) =>
            exists r.entity_id and (
                r.entity_id =~ /(?i)tiger/ or
                r.entity_id =~ /(?i)synology/ or
                r.entity_id =~ /(?i)drive_[1-8]/ or
                r.entity_id =~ /(?i)volume_1/ or
                r.entity_id =~ /(?i)cpu_(load|utilization)/ or
                r.entity_id =~ /(?i)memory_(avail|total|usage|free|swap)/ or
                r.entity_id =~ /(?i)(download|upload)_throughput/ or
                r.entity_id =~ /(?i)network_(read|write)/ or
                r.entity_id =~ /(?i)nas/
            )
        )
        |> group(columns: ["_measurement", "entity_id"])
        |> count()
        |> rename(columns: {_value: "points_24h"})
        |> yield(name: "tiger_ha_entity_counts")


// ---- Pass 2: one sample row per matching entity so we can inspect tags ----
// Tags reveal the source integration: HA's Synology DSM integration adds
// device_class/state_class/source/friendly_name; Glances adds glances_*;
// a raw script may have no integration tags at all.
samples =
    from(bucket: "homeassistant")
        |> range(start: -1h)
        |> filter(fn: (r) =>
            exists r.entity_id and (
                r.entity_id =~ /(?i)tiger/ or
                r.entity_id =~ /(?i)synology/ or
                r.entity_id =~ /(?i)drive_[1-8]/ or
                r.entity_id =~ /(?i)volume_1/ or
                r.entity_id =~ /(?i)cpu_(load|utilization)/ or
                r.entity_id =~ /(?i)memory_(avail|total|usage|free|swap)/ or
                r.entity_id =~ /(?i)(download|upload)_throughput/ or
                r.entity_id =~ /(?i)network_(read|write)/ or
                r.entity_id =~ /(?i)nas/
            )
        )
        |> last()
        |> yield(name: "tiger_ha_entity_samples")
