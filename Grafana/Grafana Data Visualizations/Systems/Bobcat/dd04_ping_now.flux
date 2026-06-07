// =============================================================================
// PANEL: Bobcat Drill-down -- Ping latency to 8.8.8.8 (now)
// Category: Glanceable
// =============================================================================
// PURPOSE
//   Current round-trip latency from the 10 Gbit NIC to Google DNS.
//   inputs.ping runs count=1 every interval; average_response_ms is the
//   single-sample RTT. A sudden climb (or null, see packet loss panel)
//   flags upstream connectivity trouble distinct from a busy host.
//
// ENTITY
//   bucket=systems, _measurement=ping, _field=average_response_ms,
//   machine=bobcat
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "ping")
  |> filter(fn: (r) => r._field == "average_response_ms")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> last()
  |> keep(columns: ["_value"])
  |> yield(name: "Ping")
