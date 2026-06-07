// =============================================================================
// PANEL: Fleet -- Bobcat Disks Bargauge (3 series in bobcat column)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   One bargauge tile occupying the bobcat-column disk slot in the
//   machine-column layout, showing Root + NVMe + Drobo as three
//   horizontal bars. Keeps bobcat at the same row height as Lion
//   (single C: stat) and Tiger (single Vol 1 stat) -- without this
//   consolidation, the bobcat column would be 3 rows taller than the
//   others.
//
//   Each per-disk pipeline returns one row (the latest used_percent),
//   labeled via set(_field). union() merges them; group() flattens the
//   tag set so Grafana sees 3 distinct series in a single result.
//
// GRAFANA PANEL CONFIG
//   Panel type     : Bar gauge (orientation=horizontal, display=lcd)
//   Unit           : percent
//   Min/Max        : 0 / 100
//   Thresholds     : green / yellow >70 / orange >85 / red >95
// =============================================================================

bobcat_root = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "disk")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> filter(fn: (r) => r.path == "/")
  |> last()
  |> keep(columns: ["_value"])
  |> set(key: "_field", value: "Root")

bobcat_nvme = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "disk")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> filter(fn: (r) => r.path == "/Volumes/nvmeStick")
  |> last()
  |> keep(columns: ["_value"])
  |> set(key: "_field", value: "NVMe")

bobcat_drobo = from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "disk")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> filter(fn: (r) => r.path == "/Volumes/Drobo")
  |> last()
  |> keep(columns: ["_value"])
  |> set(key: "_field", value: "Drobo")

union(tables: [bobcat_root, bobcat_nvme, bobcat_drobo])
  |> group()
  |> yield(name: "Bobcat Disks")
