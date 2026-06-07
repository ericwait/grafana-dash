// =============================================================================
// PANEL: Fleet -- Lion Last Seen
// Category: Liveness
// =============================================================================
// PURPOSE
//   Seconds since lion last wrote any internal_agent metric. Same shape
//   as the bobcat probe. Lion is a laptop -- expect this to spike to
//   minutes/hours when the lid is closed or the box is suspended.
//
// ENTITY
//   bucket=systems, _measurement=internal_agent, machine=lion
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : s
//   Decimals       : 0
//   Thresholds     : green / yellow >30 / orange >120 / red >300
// =============================================================================

from(bucket: "systems")
  |> range(start: -10m)
  |> filter(fn: (r) => r._measurement == "internal_agent")
  |> filter(fn: (r) => r.machine == "lion")
  |> last()
  |> map(fn: (r) => ({
      _time: r._time,
      _value: float(v: int(v: now()) - int(v: r._time)) / 1000000000.0,
  }))
  |> keep(columns: ["_value"])
  |> yield(name: "Lion Last Seen")
