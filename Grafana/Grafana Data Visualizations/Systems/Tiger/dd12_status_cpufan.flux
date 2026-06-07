// =============================================================================
// PANEL: Tiger Drill-down -- Health status (CPU fan query)
// Category: Glanceable (bespoke -- Synology), multi-query tile B
// =============================================================================
// PURPOSE
//   CPU fan status: 1 = Normal, 2 = Failed. Mini-tile B of the Health
//   status panel; renames _value to the tile label.
//
// ENTITY
//   bucket=systems, _measurement=system, _field=syno_cpu_fan_status,
//   machine=tiger
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "system")
  |> filter(fn: (r) => r._field == "syno_cpu_fan_status")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "CPU fan"})
  |> set(key: "_field", value: "CPU fan")
  |> yield(name: "CPU fan")
