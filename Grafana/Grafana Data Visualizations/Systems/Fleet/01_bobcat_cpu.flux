// =============================================================================
// PANEL: Fleet -- Bobcat CPU %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current CPU usage % on bobcat. Telegraf inputs.cpu emits per-CPU AND a
//   cpu-total row; we want the total only (cpu=cpu-total tag).
//
// ENTITY
//   bucket=systems, _measurement=cpu, _field=usage_active, machine=bobcat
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
  |> filter(fn: (r) => r.machine == "bobcat")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Bobcat CPU")
