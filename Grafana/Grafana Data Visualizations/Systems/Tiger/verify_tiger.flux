// =============================================================================
// VERIFY: tiger -- SNMP scrape from bobcat is writing to the systems bucket
// =============================================================================
// Lists every (_measurement, _field) pair landing under machine=tiger in
// the last 5 minutes, with point counts.
//
// Important: tiger has NO Telegraf running on it. Bobcat scrapes tiger
// over SNMPv2c every 30 seconds and emits the metrics with overridden
// tags (machine=tiger, host=tiger, role=nas, os=dsm). So at the 5-min
// horizon, expect ~10 samples per scalar field (30s interval, with a
// little jitter).
//
// Expected measurements on a healthy SNMP-scraped tiger:
//   cpu                    usage_user, usage_system, usage_idle (3 fields)
//   mem                    total_kib, available_kib, free_kib, buffered_kib,
//                          cached_kib, swap_total_kib, swap_free_kib (7)
//   system                 load1, load5, load15, syno_status,
//                          syno_temperature, syno_power_status,
//                          syno_system_fan_status, syno_cpu_fan_status,
//                          syno_model, syno_serial, syno_version,
//                          syno_upgrade_available (12)
//   net                    bytes_recv, bytes_sent, err_in, err_out,
//                          drop_in, drop_out per interface (6 fields x N
//                          interfaces -- eth0, eth1, bond0, etc.)
//   disk                   block_size, size_blocks, used_blocks per mount
//                          point (3 fields x M mounts -- /, /volume1, ...)
//   synology_drive         type, status, temperature per drive
//                          (3 fields x ~8 drives = ~24 rows)
//   synology_raid          status, free_size, total_size per volume/array
//                          (3 fields x N RAID rows)
//   synology_smart         id, current, worst, threshold, raw, status per
//                          (drive, attribute) -- ~6 fields x ~8 drives x
//                          ~40 attrs = ~1920 rows
//
// Total: ~2000+ rows in the count table for a fully-scraped DS1819+.
//
// Zero rows = SNMP scrape not happening. Diagnoses:
//   1. tiger_snmp.conf not in /usr/local/etc/telegraf.d/ on bobcat
//   2. $SNMP_COMMUNITY_TIGER env var not set in bobcat's launchd plist
//   3. SNMP service disabled on tiger
//   4. Tiger's firewall blocking UDP/161 from bobcat
//   5. Community string mismatch between DSM config and bobcat env var
//
// Standard measurements present but synology_* missing = SNMP works,
// but Synology MIB OIDs aren't responding. Tiger's SNMP server may need
// to be restarted (Control Panel -> Terminal & SNMP -> uncheck and
// re-check "Enable SNMPv2c service").
// =============================================================================

from(bucket: "systems")
    |> range(start: -5m)
    |> filter(fn: (r) => r.machine == "tiger")
    |> group(columns: ["_measurement", "_field"])
    |> count()
    |> yield(name: "tiger_snmp_counts")
