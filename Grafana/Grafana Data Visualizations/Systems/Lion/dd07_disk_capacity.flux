// =============================================================================
// PANEL: Lion Drill-down -- Disk capacity by drive
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current used % for each fixed drive on lion. Telegraf on Windows tags
//   the mount as "\C:" / "\D:" (backslash + drive letter + colon). One bar
//   per drive, labeled by path; new drives appear automatically.
//
// ENTITY
//   bucket=systems, _measurement=disk, _field=used_percent, machine=lion
//   tag path (one series per drive)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "disk")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> keep(columns: ["_value", "path"])
  |> rename(columns: {path: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Disk capacity")
