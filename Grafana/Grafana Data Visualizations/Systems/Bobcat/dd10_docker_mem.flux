// =============================================================================
// PANEL: Bobcat Drill-down -- Docker container memory
// Category: Retrospective (bespoke -- Docker host)
// =============================================================================
// PURPOSE
//   Per-container resident memory in bytes over time, one line per
//   container. We plot absolute `usage` (bytes) rather than usage_percent
//   because each container limit differs (and many are unlimited, where
//   the percent is meaningless). Grafana auto-formats the bytes axis.
//
// ENTITY
//   bucket=systems, _measurement=docker_container_mem, _field=usage,
//   machine=bobcat; tag container_name
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "docker_container_mem")
  |> filter(fn: (r) => r._field == "usage")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value", "container_name"])
  |> rename(columns: {container_name: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Container memory")
