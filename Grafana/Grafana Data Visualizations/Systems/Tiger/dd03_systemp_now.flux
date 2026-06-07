// =============================================================================
// PANEL: Tiger Drill-down -- System temperature (now)
// Category: Glanceable (bespoke -- Synology)
// =============================================================================
// PURPOSE
//   Current chassis/system temperature in deg C reported by the Synology
//   system MIB (synoSystemTemperature). This is the box-level temperature,
//   distinct from the per-drive temperatures tracked below.
//
// ENTITY
//   bucket=systems, _measurement=system, _field=syno_temperature,
//   machine=tiger
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "system")
  |> filter(fn: (r) => r._field == "syno_temperature")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "System temp")
