// =============================================================================
// PANEL: Bobcat Drill-down -- SMART drive temperatures
// Category: Retrospective (bespoke -- drive health)
// =============================================================================
// PURPOSE
//   Per-drive temperature in deg C over time, one line per physical device
//   (inputs.smart, one series per /dev/diskN). Climbing drive temps under
//   sustained IO are an early warning well before SMART throws an error.
//   Grouped by device so every drive smartctl can see is plotted.
//
// ENTITY
//   bucket=systems, _measurement=smart_device, _field=temp_c,
//   machine=bobcat; tag device (one line per drive)
// =============================================================================

from(bucket: "systems")
  |> range(start: v.timeRangeStart, stop: v.timeRangeStop)
  |> filter(fn: (r) => r._measurement == "smart_device")
  |> filter(fn: (r) => r._field == "temp_c")
  |> filter(fn: (r) => r.machine == "bobcat")
  |> filter(fn: (r) => r._value > 0)
  |> aggregateWindow(every: v.windowPeriod, fn: mean, createEmpty: false)
  |> keep(columns: ["_time", "_value", "device"])
  |> rename(columns: {device: "_field"})
  |> group(columns: ["_field"])
  |> yield(name: "Drive temperatures")
