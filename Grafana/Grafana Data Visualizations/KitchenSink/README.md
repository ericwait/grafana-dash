# Kitchen Sink Dashboard

One screen, no scrolling, maximally information-dense: outdoor + indoor
weather on the left, the bobcat / lion / tiger fleet on the right. Built for
an always-on 4K monitor. `build_kitchensink.py` -> `kitchensink_dashboard.json`
(uid `kitchen-sink-v1`).

It reuses the exact, verified Flux from `Weather/` and `Systems/`, so it stays
in lockstep with the per-domain dashboards it summarizes.

## Layout (24-wide grid, 32 rows tall)

```
 y=0  [ banner -------------------------------------------------------------- ]
 y=2  Temp Feels Wind Gust | Bob Lion Tiger GPU      <- "now" stat tiles
 y=6  Pres Trend Rain Rate | Bob Lion Tiger GPU         (CPU/Mem row + GPU)
 y=10 [Temp hist][Wind hist] | [Fleet CPU][Fleet Net]  <- history time series
 y=18 [Indoor temps][Lion GPU engines][Tiger drive temps]  <- deep stats
 y=27 [Indoor humidity][Disk capacity][Bobcat temps][Last seen]  <- strip
```

- Weather panels query the `homeassistant` bucket; systems panels query the
  `systems` bucket. Both resolve through the single `${DS_INFLUXDB}`
  datasource the import dialog prompts for.
- Rain and indoor-humidity tiles use a wide (`-24h` / `-6h`) lookback because
  those Home Assistant entities record-on-change; `last()` over a wide window
  always returns the current value instead of "No data" on a calm/dry day.

## Getting it on the 4K monitor, no scrolling

1. Import `kitchensink_dashboard.json` in Grafana (Dashboards -> Import),
   pick your InfluxDB datasource when prompted.
2. Open it, then add `?kiosk` to the URL (or press `d` then `k`) to hide the
   nav chrome.
3. The grid is 32 rows (~960px at 100% browser zoom). On a 4K panel, nudge the
   browser zoom up (Cmd/Ctrl-+) until the bottom strip sits flush with the
   screen edge -- that scales the fixed grid to fill the display with no
   scrollbar. ~150-175% is typical for a 27-32" 4K.

## Rebuild

```
python3 build_kitchensink.py            # from this folder
python3 ../build_all.py                 # or rebuild the whole project
.venv/bin/python ../tools/influx_probe.py --check-only *.flux   # verify rows
```

The three `*_history.flux` envelope queries report a probe error
(`time >= duration`) because the probe substitutes `v.timeRangeStart` with a
relative duration; the identical pattern in `Weather/Wind/05_speed_envelope`
runs correctly inside Grafana, where that variable is an absolute time.
