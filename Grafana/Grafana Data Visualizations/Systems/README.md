# Systems Dashboards

Dashboards backed by Home Assistant system-monitor / Glances telemetry written
to the `homeassistant` InfluxDB bucket. Same data source as `Weather/`, but the
metrics are `sensor.<machine>_*` (CPU, memory, disk, network, uptime).

## Plan

1. **Fleet view first** — one dashboard, one screen, "is anything sick?"
   answer per host (Bobcat, Lion, Tiger). Each metric gets a repeating panel
   driven by a `host` template variable when possible.
2. **Per-host drill-down dashboards** — same panel library, scoped to one
   machine for deep inspection.

## Conventions inherited from `Weather/`

- Single bucket: `homeassistant`.
- Hybrid templating: templatize the per-host repeats, hardcode bespoke ones.
- Flux conventions: per-entity smoothing, buffer-aware window, friendly
  column renames, `yield()` at the end.
- ASCII-only inside `.flux` and `.json` artifacts (Grafana 12 import).
- Shared panel factories live in `../grafana_panels.py`.

## Status

- `_probes/01_all_measurements.flux` — list every measurement (= unit class)
  in the bucket.
- `_probes/02_machine_entity_ids.flux` — every entity_id naming Bobcat /
  Lion / Tiger (case-insensitive substring).
- `_probes/03_all_tag_keys.flux` — proves whether a `host` /
  `friendly_name` tag exists for grouping.
- `_probes/04_entity_measurement_field_counts.flux` — per-(entity,
  measurement, field) point counts in the last hour.
- `_probes/05_latest_values_per_entity.flux` — most recent value per
  (entity, measurement) for sanity-checking units.
- `_probes/00_entity_discovery.flux` — same five queries combined into one
  file (multiple `yield()` calls) if you want to run them in a single paste.
- `systems_entities.md` — **TODO** once the probe results land.
- Per-dashboard subfolders:
    - `Fleet/` — **DONE.** `build_fleet.py` -> `fleet_dashboard.json`
      (uid `systems-fleet-v1`): the glance view (CPU/mem/disk/last-seen
      per host + CPU & network history).
    - `Bobcat/` — **DONE.** `build_bobcat.py` -> `bobcat_dashboard.json`
      (uid `systems-bobcat-v1`). Hybrid drill-down: core stats + CPU/mem
      history, disk-by-mount, per-NIC throughput; bespoke Docker
      container CPU/mem, SMART drive temps, and CPU/battery SMC temps.
    - `Lion/` — **DONE.** `build_lion.py` -> `lion_dashboard.json`
      (uid `systems-lion-v1`). Core + bespoke NVIDIA GPU section:
      utilization by engine, temperature + power, VRAM %, clocks.
    - `Tiger/` — **DONE.** `build_tiger.py` -> `tiger_dashboard.json`
      (uid `systems-tiger-v1`). Core (computed CPU/mem, load avg, volume
      capacity) + bespoke Synology section: per-drive temps (now +
      history) and a fan/power/RAID health tile.

  Drill-down panel artifacts use a `dd##_*` numeric prefix to keep them
  distinct from the Telegraf/SNMP deploy files that share each folder.
  All four are registered in the root `build_all.py`; every panel Flux
  was verified to return rows against the live `systems` bucket.

Run the probes in numeric order in Grafana Explore (Flux mode, time range
"Last 1 hour" for 3-5). Paste the result CSVs into chat or drop them in
`_probes/<probe>.csv` and I'll ingest them.
