// =============================================================================
// PANEL: Fleet -- Lion Memory %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current memory usage % on lion (Windows). Telegraf inputs.mem on
//   Windows emits used_percent identically to macOS.
//
// ENTITY
//   bucket=systems, _measurement=mem, _field=used_percent, machine=lion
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
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Lion Memory")
