// =============================================================================
// PANEL: Fleet -- Bobcat NVMe Stick %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   External NVMe enclosure mounted at /Volumes/nvmeStick on bobcat.
//   Roughly 1.8 TB used as fast working storage (probably Immich working
//   set, scratch space). Worth a top-row tile because it fills faster
//   than the Drobo and matters for active workflows.
//
// ENTITY
//   bucket=systems, _measurement=disk, _field=used_percent
//   tags: machine=bobcat, path=/Volumes/nvmeStick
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
  |> filter(fn: (r) => r.path == "/Volumes/nvmeStick")
  |> last()
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "NVMe"})
  |> set(key: "_field", value: "NVMe")
  |> yield(name: "NVMe")
