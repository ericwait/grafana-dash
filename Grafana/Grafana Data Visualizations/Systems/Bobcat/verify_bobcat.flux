// =============================================================================
// VERIFY: bobcat -- Telegraf is writing to the systems bucket
// =============================================================================
// Lists every (_measurement, _field) pair Telegraf has written in the last
// 5 minutes, scoped to machine=bobcat, with point counts.
//
// Expected on a healthy bobcat:
//   cpu                    usage_active, usage_user, usage_system, ...
//   mem                    used_percent, available, total, ...
//   swap                   used, free
//   disk                   used_percent, used, free, total (per Volume)
//   diskio                 read_bytes, write_bytes, reads, writes
//   net                    bytes_recv, bytes_sent, err_in, err_out, drop_in,
//                          drop_out (per en* interface -- the err/drop fields
//                          are how we catch a flapping 10 Gbit NIC)
//   system                 load1, load5, load15, uptime, n_cpus
//   processes              total, running, sleeping
//   ping                   percent_packet_loss, average_response_ms,
//                          maximum_response_ms (for 8.8.8.8 connectivity)
//   docker                 n_containers_running, n_containers, ...
//   docker_container_cpu   usage_percent per container (InfluxDB, Grafana,
//                          Immich server, etc.)
//   docker_container_mem   usage, limit per container
//   docker_container_net   rx_bytes, tx_bytes per container
//   docker_container_blkio io_service_bytes_recursive per container
//   smart_device           temp_c, exit_status per drive
//   smart_attribute        raw_value per (drive, attribute)
//   mac_smc                value (with group=temperature|fan and
//                          sensor=<SMC code> tags)
//   procstat               cpu_usage, memory_rss per VM runtime
//                          (Parallels / VMware / VirtualBox / QEMU)
//   internal_*             Telegraf self-metrics
//
// Zero rows = Telegraf not running on bobcat, wrong bucket, missing token,
//             or machine=bobcat tag missing.
// =============================================================================

from(bucket: "systems")
    |> range(start: -5m)
    |> filter(fn: (r) => r.machine == "bobcat")
    |> group(columns: ["_measurement", "_field"])
    |> count()
    |> yield(name: "bobcat_telegraf_counts")
