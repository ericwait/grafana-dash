// =============================================================================
// PANEL: Tiger Drill-down -- Drive temperatures (now)
// Category: Glanceable (bespoke -- Synology)
// =============================================================================
// PURPOSE
//   Current temperature in deg C for each of the 8 bays, one bar per drive
//   (synology_drive table, tag id = "Disk 1".."Disk 8"). A single hot drive
//   relative to its neighbors is an early failure / airflow signal. Drives
//   that do not report SMART temp publish -1; we drop those (temp > 0).
//
// ENTITY
//   bucket=systems, _measurement=synology_drive, _field=temperature,
//   machine=tiger; tag id (one bar per bay)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "synology_drive")
  |> filter(fn: (r) => r._field == "temperature")
  |> filter(fn: (r) => r.machine == "tiger")
  |> filter(fn: (r) => r._value > 0)
  |> last()
  |> keep(columns: ["_value", "id"])
  |> rename(columns: {id: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Drive temperatures")
