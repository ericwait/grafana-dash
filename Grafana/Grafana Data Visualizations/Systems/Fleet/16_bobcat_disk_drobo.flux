// =============================================================================
// PANEL: Fleet -- Bobcat Drobo %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Drobo DAS mounted at /Volumes/Drobo on bobcat. 96 TiB array used as
//   bulk media / archive storage. Slow but big -- the % climbs gradually
//   over months, so yellow/orange thresholds give plenty of lead time to
//   buy more capacity.
//
// ENTITY
//   bucket=systems, _measurement=disk, _field=used_percent
//   tags: machine=bobcat, path=/Volumes/Drobo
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
  |> filter(fn: (r) => r.machine == "bobcat")
  |> filter(fn: (r) => r.path == "/Volumes/Drobo")
  |> last()
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "Drobo"})
  |> set(key: "_field", value: "Drobo")
  |> yield(name: "Drobo")
