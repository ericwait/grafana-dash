// =============================================================================
// PANEL: Bobcat Drill-down -- Disk capacity by mount
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current used % for every mounted volume on bobcat, one bar per mount.
//   inputs.disk emits one series per path. macOS floods this with ~180
//   Time Machine snapshot mounts (/Volumes/.timemachine/.../*.backup) and
//   synthetic firmlinks (/System/Volumes/*), so we scope to the real
//   volumes: the root "/" plus any single-segment /Volumes/<name> that is
//   not hidden (no leading dot) and has no deeper path. The path tag
//   becomes the bar label, so new real volumes appear automatically.
//
// ENTITY
//   bucket=systems, _measurement=disk, _field=used_percent, machine=bobcat
//   tag path (one series per mount)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "disk")
  |> filter(fn: (r) => r._field == "used_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> filter(fn: (r) => r.path == "/" or r.path =~ /^\/Volumes\/[^\/.][^\/]*$/)
  |> last()
  |> keep(columns: ["_value", "path"])
  |> rename(columns: {path: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Disk capacity")
