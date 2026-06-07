// =============================================================================
// PANEL: Fleet -- Bobcat Last Seen
// Category: Liveness
// =============================================================================
// PURPOSE
//   Seconds since bobcat last wrote any internal_agent metric. The
//   Telegraf inputs.internal block emits internal_agent every collection
//   interval (10s on bobcat), so a healthy bobcat reads <15s. Anything
//   >60s suggests Telegraf is stuck or the box is offline.
//
// ENTITY
//   bucket=systems, _measurement=internal_agent, machine=bobcat
//   (we filter to internal_agent because it is the canonical liveness
//    metric -- if Telegraf is running at all, this is being written)
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : s (seconds; Grafana auto-formats >60s as "1m" etc.)
//   Decimals       : 0
//   Thresholds     : green / yellow >30 / orange >120 / red >300
// =============================================================================

from(bucket: "systems")
  |> range(start: -10m)
  |> filter(fn: (r) => r._measurement == "internal_agent")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> last()
  |> map(fn: (r) => ({
      _time: r._time,
      _value: float(v: int(v: now()) - int(v: r._time)) / 1000000000.0,
  }))
  |> keep(columns: ["_value"])
  |> yield(name: "Bobcat Last Seen")
