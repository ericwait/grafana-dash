// =============================================================================
// PANEL: Tiger Drill-down -- Volume capacity
// Category: Glanceable (bespoke -- Synology)
// =============================================================================
// PURPOSE
//   Used % per Synology volume, computed from the synology_raid table as
//   (total_size - free_size) / total_size. One bar per volume (Volume 1 is
//   the ~60 TB main array), labeled by the volume name. Using synology_raid
//   avoids the dozens of bind-mount and pseudo-memory rows the disk table
//   carries.
//
// ENTITY
//   bucket=systems, _measurement=synology_raid, machine=tiger
//   fields: total_size, free_size (bytes); tag name (one series per volume)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "synology_raid")
  |> filter(fn: (r) => r._field == "total_size" or r._field == "free_size")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> pivot(rowKey: ["name"], columnKey: ["_field"], valueColumn: "_value")
  |> map(fn: (r) => ({
      name: r.name,
      _value: (float(v: r.total_size) - float(v: r.free_size))
          / float(v: r.total_size) * 100.0,
  }))
  |> keep(columns: ["_value", "name"])
  |> rename(columns: {name: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Volume capacity")
