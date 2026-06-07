// =============================================================================
// PANEL: Tiger Drill-down -- Health status (Power query)
// Category: Glanceable (bespoke -- Synology), multi-query tile C
// =============================================================================
// PURPOSE
//   Power-supply status: 1 = Normal, 2 = Failed. Mini-tile C of the Health
//   status panel; renames _value to the tile label.
//
// ENTITY
//   bucket=systems, _measurement=system, _field=syno_power_status,
//   machine=tiger
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "system")
  |> filter(fn: (r) => r._field == "syno_power_status")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "Power"})
  |> set(key: "_field", value: "Power")
  |> yield(name: "Power")
