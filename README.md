# Grafana Data Visualizations

Code-generated [Grafana](https://grafana.com/) dashboards for a home-lab
InfluxDB instance. Flux queries and Python build scripts are the source of
truth; the `*.panel.json` and `*_dashboard.json` artifacts are generated and
import-ready.

## What's here

```
Grafana/Grafana Data Visualizations/
├── grafana_panels.py     # shared panel factories + dashboard envelope
├── build_all.py          # rebuilds every dashboard (--verify hits live InfluxDB)
├── requirements.txt      # influxdb-client, pandas, python-dotenv, ciso8601
├── tools/influx_probe.py # ad-hoc Flux runner for schema/data verification
├── Weather/              # Lightning, Wind, Atmospheric dashboards
├── Systems/              # Fleet + per-host (Bobcat, Lion, Tiger) dashboards
└── KitchenSink/          # single dense all-in-one screen
```

Each dashboard lives in its own folder as a set of `NN_name.flux` query files,
matching `NN_name.panel.json` artifacts, and a `build_*.py` script that
assembles them into an importable dashboard JSON.

## Usage

```sh
cd "Grafana/Grafana Data Visualizations"
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

python3 build_all.py            # regenerate all dashboard JSON
python3 build_all.py --verify   # also run each Flux against live InfluxDB
```

Import the generated `*_dashboard.json` into Grafana; the import dialog
resolves the `${DS_INFLUXDB}` datasource placeholder to your InfluxDB source.

## Configuration

The build scripts generate JSON offline and need no credentials. The
`--verify` flag and `tools/influx_probe.py` connect to InfluxDB and read their
config from a `.env` file — copy `.env.example` and fill in the values:

```sh
cp "Grafana/Grafana Data Visualizations/.env.example" \
   "Grafana/Grafana Data Visualizations/.env"
```

> **Note:** this tree lives under a Box cloud-sync folder. Keep secrets out of
> Git (`.env` is gitignored) and prefer a read-only InfluxDB token. See the
> security note in `.env.example`.

## License

[MIT](LICENSE) © 2026 Eric Wait
