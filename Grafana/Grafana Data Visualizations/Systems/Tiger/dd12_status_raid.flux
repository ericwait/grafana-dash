// =============================================================================
// PANEL: Tiger Drill-down -- Health status (RAID query)
// Category: Glanceable (bespoke -- Synology), multi-query tile D
// =============================================================================
// PURPOSE
//   RAID/volume status from the synology_raid table: 1 = Normal, 2-10 =
//   in-progress activity (repair / scrub / expand), 11 = Degraded, 12 =
//   Crashed. Mini-tile D of the Health status panel; renames _value to the
//   tile label. If more than one volume exists this reduces to the last
//   one; split per name if that ever matters.
//
// ENTITY
//   bucket=systems, _measurement=synology_raid, _field=status, machine=tiger
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "synology_raid")
  |> filter(fn: (r) => r._field == "status")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "RAID"})
  |> set(key: "_field", value: "RAID")
  |> yield(name: "RAID")
