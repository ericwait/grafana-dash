// =============================================================================
// PANEL: Fleet -- Bobcat Disk %
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current root volume usage % on bobcat. Telegraf inputs.disk emits one
//   row per mount; we filter to / (the macOS APFS root). Adjust to a
//   different path (/Volumes/Drobo, /Volumes/lacie) if a different volume
//   is more useful as the glanceable health indicator.
//
// ENTITY
//   bucket=systems, _measurement=disk, _field=used_percent
//   tags: machine=bobcat, path=/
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
  |> filter(fn: (r) => r.path == "/")
  |> last()
  |> keep(columns: ["_value"])
  |> rename(columns: {_value: "Root"})
  |> set(key: "_field", value: "Root")
  |> yield(name: "Root")
