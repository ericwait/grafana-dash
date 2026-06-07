// =============================================================================
// VERIFY: Lion -- Telegraf is writing to the systems bucket
// =============================================================================
// Run after first starting telegraf to confirm data is arriving. Lists every
// (_measurement, _field) pair Telegraf has written in the last 5 minutes,
// scoped to machine=lion, with point counts.
//
// Expected on a healthy Lion:
//   cpu                          usage_active, usage_user, usage_system, ...
//   mem                          used_percent, available, total, ...
//   swap                         used, free
//   disk                         used_percent, used, free, total
//   diskio                       read_bytes, write_bytes, reads, writes
//   net                          bytes_recv, bytes_sent
//   system                       load1, load5, load15, uptime
//   nvidia_smi                   temperature_gpu, utilization_gpu, ...
//   win_gpu_engine               Utilization_Percentage
//   win_gpu_adapter_memory       Dedicated_Usage, Shared_Usage, Total_Committed
//   win_physical_disk            Current_Disk_Queue_Length, Pct_Disk_Time, ...
//   smart_device / smart_attrs   per-drive SMART attributes (no NVMe vendor extras)
//   Win32_Battery                EstimatedChargeRemaining, EstimatedRunTime, ...
//   procstat                     cpu_usage, memory_rss per process_name tag
//   lhm                          per-(hardware, group, sensor, type) value
//   win_services                 state, startup_mode for selected services
//   internal_*                   Telegraf self-metrics (gather time, write errors)
//
// Zero rows = telegraf not running, wrong bucket, missing token, or
//             missing machine=lion tag (check global_tags in telegraf.conf).
// =============================================================================

from(bucket: "systems")
    |> range(start: -5m)
    |> filter(fn: (r) => r.machine == "lion")
    |> group(columns: ["_measurement", "_field"])
    |> count()
    |> yield(name: "lion_telegraf_counts")
