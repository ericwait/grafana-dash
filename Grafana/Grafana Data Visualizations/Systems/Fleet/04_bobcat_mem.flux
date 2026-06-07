// =============================================================================
// PANEL: Fleet -- Bobcat Memory %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current memory usage % on bobcat. Telegraf inputs.mem on macOS emits
//   used_percent directly, so no arithmetic needed.
//
// ENTITY
//   bucket=systems, _measurement=mem, _field=used_percent, machine=bobcat
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : percent
//   Decimals       : 1
//   Thresholds     : green / yellow >70 / orange >85 / red >95
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mem")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Bobcat Memory")
