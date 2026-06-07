// =============================================================================
// PANEL: Tiger Drill-down -- System status (now)
// Category: Glanceable (bespoke -- Synology)
// =============================================================================
// PURPOSE
//   Overall Synology system status (synoSystemStatus): 1 = Normal, 2 =
//   Failed. The panel maps the raw integer to OK / Failed text and colors
//   green / red via thresholds (anything above 1 is red).
//
// ENTITY
//   bucket=systems, _measurement=system, _field=syno_status, machine=tiger
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "system")
  |> filter(fn: (r) => r._field == "syno_status")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "System status")
