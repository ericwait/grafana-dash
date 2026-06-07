// =============================================================================
// PANEL: Bobcat Drill-down -- Docker container CPU %
// Category: Retrospective (bespoke -- Docker host)
// =============================================================================
// PURPOSE
//   Per-container CPU usage % over time, one line per container
//   (InfluxDB, Grafana, Immich, ...). usage_percent is the Docker-native
//   normalized figure (already scaled across host cores). Grouping by
//   container_name draws every container without naming them, so new
//   containers appear automatically.
//
// ENTITY
//   bucket=systems, _measurement=docker_container_cpu,
//   _field=usage_percent, machine=bobcat; tag container_name
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "docker_container_cpu")
  |> filter(fn: (r) => r._field == "usage_percent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value", "container_name"])
  |> rename(columns: {container_name: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Container CPU")
