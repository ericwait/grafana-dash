// =============================================================================
// VALIDATION PROBES for 01_distance_to_last_strike
// =============================================================================
// Run these in InfluxDB Data Explorer (Flux mode), or paste into a throwaway
// Grafana panel set to "Table" view. Each is independent -- run one at a time
// and check the output before moving on.
//
// Expected outcome: PROBE 1 returns > 0, PROBE 2 returns one row with a
// numeric _value in miles and a recent _time, PROBE 3 returns the same shape
// the production panel will emit. If any probe surprises you, that is the bug.
// =============================================================================


// -----------------------------------------------------------------------------
// PROBE 1 -- Does the entity exist and have data in the last 7 days?
// Expected: a single count value > 0 (records per day during a quiet week
// will still be at least a handful; ~35 min sample rate ~= 40/day even idle).
// -----------------------------------------------------------------------------
from(bucket: "homeassistant")
  |> range(start: -7d)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_lightning_last_distance")
  |> filter(fn: (r) => r["_field"] == "value")
  |> count()


// -----------------------------------------------------------------------------
// PROBE 2 -- What does the most recent record look like?
// Expected: one row. Inspect _time (when was the last strike report?),
// _value (distance in miles), _measurement (probably "mi" or "value"), and
// confirm no surprising tags/fields.
// -----------------------------------------------------------------------------
from(bucket: "homeassistant")
  |> range(start: -7d)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_lightning_last_distance")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()


// -----------------------------------------------------------------------------
// PROBE 3 -- Full production query.
// Expected: one row with a single column "Distance (mi)" and the same numeric
// value PROBE 2 returned. If this errors or returns the wrong shape, the bug
// is in the shape/rename pipeline at the bottom of the production panel.
// -----------------------------------------------------------------------------
from(bucket: "homeassistant")
  |> range(start: -7d)
  |> filter(fn: (r) => r["entity_id"] == "cobham_ln_lightning_last_distance")
  |> filter(fn: (r) => r["_field"] == "value")
  |> last()
  |> drop(columns: ["_measurement", "_field"])
  |> group()
  |> pivot(rowKey: ["_time"], columnKey: ["entity_id"], valueColumn: "_value")
  |> rename(columns: {cobham_ln_lightning_last_distance: "Distance (mi)"})
  |> yield(name: "Distance to Last Strike")


// =============================================================================
// THINGS TO REPORT BACK
// =============================================================================
// 1. PROBE 1 count value (sanity)
// 2. PROBE 2 _time (how recent is the latest record?) and _value
// 3. PROBE 3 -- did the column rename land cleanly, or did pivot complain?
// 4. Any unexpected columns in PROBE 2 (tags from HA like `domain`, `source`)
//    that we may want to drop in the production query for cleanliness.
// =============================================================================
