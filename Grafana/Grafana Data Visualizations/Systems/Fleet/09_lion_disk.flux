// =============================================================================
// PANEL: Fleet -- Lion Disk %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current C: drive usage % on lion. Telegraf inputs.disk on Windows
//   prefixes the drive letter with a backslash, so the path tag value is
//   "\C:" -- which in Flux is written as "\\C:" because backslash needs
//   escaping inside the string literal.
//
//   Lion also publishes a "\D:" drive (~30% used at last check); add a
//   sibling panel if you care about that one too.
//
// ENTITY
//   bucket=systems, _measurement=disk, _field=used_percent
//   tags: machine=lion, path=\C:
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : percent
//   Decimals       : 1
//   Thresholds     : green / yellow >70 / orange >85 / red >95
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "disk")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "lion")
  |> filter(fn: (r) => r.path == "\\C:")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Lion Disk")
