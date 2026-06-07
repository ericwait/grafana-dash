// =============================================================================
// PANEL: Fleet -- Lion CPU %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current CPU usage % on lion (Windows). Same Telegraf inputs.cpu schema
//   as bobcat -- cpu=cpu-total row holds the aggregate.
//
// ENTITY
//   bucket=systems, _measurement=cpu, _field=usage_active, machine=lion
//   tag cpu=cpu-total (Telegraf native)
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : percent
//   Decimals       : 1
//   Thresholds     : green / yellow >50 / orange >75 / red >90
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r._field == "usage_active")
  |> filter(fn: (r) => r.cpu == "cpu-total")
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Lion CPU")
