// =============================================================================
// PANEL: Fleet -- Tiger Last Seen
// Category: Liveness
// =============================================================================
// PURPOSE
//   Seconds since tiger last had SNMP data scraped successfully. There is
//   NO Telegraf running on tiger -- bobcat scrapes it via SNMP every 30s.
//   So "last seen" really means "last successful SNMP poll from bobcat".
//
//   We filter on _measurement=cpu (the lightest SNMP query in our config,
//   just three scalar fields) because internal_agent does not exist for
//   tiger (no agent on the box). Any tiger-tagged write proves the SNMP
//   path is alive.
//
// ENTITY
//   bucket=systems, machine=tiger, _measurement=cpu
//
// GRAFANA PANEL CONFIG
//   Panel type     : Stat
//   Unit           : s
//   Decimals       : 0
//   Thresholds     : green / yellow >60 / orange >180 / red >600
//                    (looser than bobcat/lion because SNMP scrape is 30s)
// =============================================================================

from(bucket: "systems")
  |> range(start: -10m)
  |> filter(fn: (r) => r._measurement == "cpu")
  |> filter(fn: (r) => r.machine == "tiger")
  |> last()
  |> map(fn: (r) => ({
      _time: r._time,
      _value: float(v: int(v: now()) - int(v: r._time)) / 1000000000.0,
  }))
  |> keep(columns: ["_value"])
  |> yield(name: "Tiger Last Seen")
