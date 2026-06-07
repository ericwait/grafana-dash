// =============================================================================
// PANEL: Bobcat Drill-down -- CPU & battery temperature (SMC)
// Category: Retrospective (bespoke -- Apple SMC)
// =============================================================================
// PURPOSE
//   On-die CPU and battery temperatures from the Apple SMC via the
//   mac_temps.sh / iStats helper. The helper also publishes ~43 raw
//   4-character SMC keys (TC0P, TG0P, Th1H, ...) under group=temperature,
//   but those are cryptic and model-specific; here we keep only the two
//   human-meaningful named sensors (cpu, battery). To inspect a raw key,
//   change the sensor filter below.
//
// ENTITY
//   bucket=systems, _measurement=mac_smc, _field=value, machine=bobcat
//   tags: group=temperature, sensor in {cpu, battery}
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "mac_smc")
  |> filter(fn: (r) => r._field == "value")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> filter(fn: (r) => r.group == "temperature")
  |> filter(fn: (r) => r.sensor == "cpu" or r.sensor == "battery")
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value", "sensor"])
  |> rename(columns: {sensor: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "SMC temperatures")
