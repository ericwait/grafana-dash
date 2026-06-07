// =============================================================================
// PANEL: Tiger Drill-down -- Health status (System fan query)
// Category: Glanceable (bespoke -- Synology), multi-query tile A
// =============================================================================
// PURPOSE
//   System (chassis) fan status: 1 = Normal, 2 = Failed. One of four
//   mini-tiles in the Health status panel; renames _value to the tile label.
//
// ENTITY
//   bucket=systems, _measurement=system, _field=syno_system_fan_status,
//   machine=tiger
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "system")
  |> filter(fn: (r) => r._field == "syno_system_fan_status")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "System fan"})
  |> set(key: "_field", value: "System fan")
  |> yield(name: "System fan")
