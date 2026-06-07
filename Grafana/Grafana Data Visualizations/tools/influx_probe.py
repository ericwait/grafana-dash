#!/usr/bin/env python3
"""
Run Flux files against the live InfluxDB and write the results to CSV.

Two primary use cases:

  1) DISCOVERY -- pull entity / schema inventory out of InfluxDB
     so we know what to build panels for.

         python3 tools/influx_probe.py Systems/_probes/01_all_measurements.flux
         python3 tools/influx_probe.py Systems/_probes/*.flux

     Each run writes a CSV next to the .flux file. Inspect the CSV directly,
     or paste it into chat so we can design the next panel.

  2) BUILD VERIFICATION -- after a dashboard rebuild, ensure every panel
     Flux still returns at least one row against the live bucket.

         python3 tools/influx_probe.py --check-only Weather/Wind/*.flux

     Exits non-zero if any query fails or returns zero rows.

     This mode is wired into build_all.py via the --verify flag.

GRAFANA VARIABLE SUBSTITUTION
-----------------------------------------------------------------------------
Panel Flux queries reference Grafana-injected variables like v.timeRangeStart
and v.windowPeriod. InfluxDB by itself does not know what those mean, so this
script substitutes literal Flux values before sending the query. Defaults:

    v.timeRangeStart  -> -1h
    v.timeRangeStop   -> now()
    v.windowPeriod    -> 1m

Override on the command line:

    --time-range-start "-24h"
    --time-range-stop  "now()"
    --window-period    "5m"

CONNECTION CONFIG
-----------------------------------------------------------------------------
Reads INFLUX_URL, INFLUX_TOKEN, INFLUX_ORG, INFLUX_BUCKET from a .env file in
the project root (override with --env-file). See .env.example for details.
"""
from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path
from typing import Iterable, List, Optional, Tuple

try:
    import pandas as pd
except ImportError:
    print(
        "ERROR: pandas not installed. Run: pip install -r requirements.txt",
        file=sys.stderr,
    )
    sys.exit(2)

try:
    from dotenv import load_dotenv
except ImportError:
    print(
        "ERROR: python-dotenv not installed. Run: pip install -r requirements.txt",
        file=sys.stderr,
    )
    sys.exit(2)

try:
    from influxdb_client import InfluxDBClient
    from influxdb_client.client.exceptions import InfluxDBError
except ImportError:
    print(
        "ERROR: influxdb-client not installed. Run: pip install -r requirements.txt",
        file=sys.stderr,
    )
    sys.exit(2)


PROJECT_ROOT = Path(__file__).resolve().parent.parent


# -----------------------------------------------------------------------------
# Grafana variable substitution
# -----------------------------------------------------------------------------

def substitute_grafana_vars(
    flux: str,
    time_range_start: str = "-1h",
    time_range_stop: str = "now()",
    window_period: str = "1m",
) -> str:
    """Replace Grafana-injected Flux variables with literal values.

    We use word-boundary regex so we don't accidentally rewrite something like
    `v.timeRangeStartAlt` (hypothetical, but safer to be precise).

    For v.timeRangeStop and now() we leave the value as a bare Flux expression
    (no quotes), matching how Grafana injects them. For start times we accept
    either bare durations like "-1h" or absolute timestamps like
    "2026-01-01T00:00:00Z" -- either is valid Flux at the position it appears.
    """
    subs = {
        r"\bv\.timeRangeStart\b": time_range_start,
        r"\bv\.timeRangeStop\b":  time_range_stop,
        r"\bv\.windowPeriod\b":   window_period,
    }
    out = flux
    for pattern, replacement in subs.items():
        out = re.sub(pattern, replacement, out)
    return out


# -----------------------------------------------------------------------------
# Output formatting
# -----------------------------------------------------------------------------

# Metadata columns the InfluxDB Flux client adds that are rarely useful when
# eyeballing a CSV. Drop them on write unless --keep-metadata is set.
INFLUX_METADATA_COLUMNS = ("result", "table", "_start", "_stop")


def normalize_frames(result) -> List[pd.DataFrame]:
    """Coerce InfluxDBClient.query_data_frame output into a list of frames.

    The client returns:
      - a single DataFrame for a query with one yield
      - a list of DataFrames for a query with multiple yields
      - an empty list for an empty result
    Normalize to "always a list" so downstream code is uniform.
    """
    if result is None:
        return []
    if isinstance(result, list):
        return [df for df in result if df is not None and not df.empty]
    if isinstance(result, pd.DataFrame):
        return [result] if not result.empty else []
    # Some client versions yield generators; convert.
    return [df for df in list(result) if df is not None and not df.empty]


def yield_name(df: pd.DataFrame, fallback: str) -> str:
    """Return the Flux yield() name for a DataFrame, or a fallback."""
    if "result" in df.columns and len(df["result"].unique()) == 1:
        return str(df["result"].iloc[0])
    return fallback


def write_frames(
    frames: List[pd.DataFrame],
    flux_path: Path,
    out_dir: Optional[Path],
    keep_metadata: bool,
) -> List[Path]:
    """Write each DataFrame to CSV; return the list of file paths written."""
    target_dir = out_dir if out_dir is not None else flux_path.parent
    target_dir.mkdir(parents=True, exist_ok=True)
    base = flux_path.stem
    written: List[Path] = []

    for i, df in enumerate(frames):
        out_df = df if keep_metadata else df.drop(
            columns=[c for c in INFLUX_METADATA_COLUMNS if c in df.columns],
            errors="ignore",
        )
        if len(frames) == 1:
            csv_name = f"{base}.csv"
        else:
            csv_name = f"{base}.{yield_name(df, str(i))}.csv"
        out_path = target_dir / csv_name
        out_df.to_csv(out_path, index=False)
        written.append(out_path)
    return written


# -----------------------------------------------------------------------------
# Core run
# -----------------------------------------------------------------------------

def run_flux_file(
    client: InfluxDBClient,
    org: str,
    flux_path: Path,
    *,
    time_range_start: str,
    time_range_stop: str,
    window_period: str,
) -> Tuple[List[pd.DataFrame], Optional[str]]:
    """Run one .flux file. Returns (frames, error_message_or_None)."""
    try:
        raw = flux_path.read_text()
    except OSError as exc:
        return [], f"could not read file: {exc}"
    flux = substitute_grafana_vars(
        raw,
        time_range_start=time_range_start,
        time_range_stop=time_range_stop,
        window_period=window_period,
    )
    try:
        result = client.query_api().query_data_frame(query=flux, org=org)
    except InfluxDBError as exc:
        return [], f"InfluxDB error: {exc}"
    except Exception as exc:  # network errors, etc.
        return [], f"{type(exc).__name__}: {exc}"
    return normalize_frames(result), None


def total_rows(frames: Iterable[pd.DataFrame]) -> int:
    return sum(len(df) for df in frames)


# -----------------------------------------------------------------------------
# CLI
# -----------------------------------------------------------------------------

def build_arg_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(
        description=(
            "Run Flux files against the live InfluxDB and write results to "
            "CSV (or just verify the queries return rows)."
        ),
    )
    p.add_argument("flux_files", nargs="+", help="One or more .flux files.")
    p.add_argument(
        "--out-dir",
        type=Path,
        default=None,
        help="Directory to write CSVs into. Default: alongside each .flux file.",
    )
    p.add_argument(
        "--check-only",
        action="store_true",
        help="Do not write CSV. Print per-file pass/fail and exit non-zero if any "
             "query errors or returns zero rows.",
    )
    p.add_argument(
        "--keep-metadata",
        action="store_true",
        help="Keep result/table/_start/_stop columns in the CSV.",
    )
    p.add_argument(
        "--env-file",
        type=Path,
        default=PROJECT_ROOT / ".env",
        help="Path to .env file. Default: <project_root>/.env",
    )
    p.add_argument("--time-range-start", default="-1h",
                   help="Substituted for v.timeRangeStart. Default -1h.")
    p.add_argument("--time-range-stop", default="now()",
                   help="Substituted for v.timeRangeStop. Default now().")
    p.add_argument("--window-period", default="1m",
                   help="Substituted for v.windowPeriod. Default 1m.")
    p.add_argument("--quiet", action="store_true",
                   help="Suppress per-file success messages.")
    return p


def load_env(env_file: Path) -> dict:
    """Load .env and return the four InfluxDB connection settings.

    If env_file exists, load it. If it does not exist, fall through to the
    process environment (so the user can `export INFLUX_TOKEN=...` inline)
    without auto-discovering some other .env on the filesystem.
    """
    if env_file.exists():
        load_dotenv(dotenv_path=env_file)
    # else: rely on whatever is already in os.environ; do not auto-discover.

    settings = {
        "url":    os.getenv("INFLUX_URL"),
        "token":  os.getenv("INFLUX_TOKEN"),
        "org":    os.getenv("INFLUX_ORG"),
        "bucket": os.getenv("INFLUX_BUCKET"),
    }
    missing = []
    for key, val in settings.items():
        if not val:
            missing.append("INFLUX_" + key.upper())
    if missing:
        print(
            "ERROR: missing required env vars: "
            + ", ".join(missing)
            + f"\n  Looked at: {env_file} (existed: {env_file.exists()})"
            + "\n  Copy .env.example to .env and fill in real values, OR"
            + "  export them in your shell before running this script.",
            file=sys.stderr,
        )
        sys.exit(2)
    return settings


def main(argv: Optional[List[str]] = None) -> int:
    args = build_arg_parser().parse_args(argv)
    settings = load_env(args.env_file)

    flux_paths = [Path(p) for p in args.flux_files]
    missing = [p for p in flux_paths if not p.exists()]
    if missing:
        for p in missing:
            print(f"ERROR: file not found: {p}", file=sys.stderr)
        return 2

    failures: List[Tuple[Path, str]] = []
    empties:  List[Path] = []
    successes: List[Tuple[Path, int, List[Path]]] = []

    with InfluxDBClient(
        url=settings["url"], token=settings["token"], org=settings["org"]
    ) as client:
        for flux_path in flux_paths:
            frames, err = run_flux_file(
                client,
                settings["org"],
                flux_path,
                time_range_start=args.time_range_start,
                time_range_stop=args.time_range_stop,
                window_period=args.window_period,
            )
            if err:
                failures.append((flux_path, err))
                print(f"  FAIL  {flux_path}: {err}", file=sys.stderr, flush=True)
                continue
            n = total_rows(frames)
            if n == 0:
                empties.append(flux_path)
                print(f"  EMPTY {flux_path}: 0 rows returned", flush=True)
                continue
            if args.check_only:
                successes.append((flux_path, n, []))
                if not args.quiet:
                    print(f"  OK    {flux_path}: {n} row(s)", flush=True)
            else:
                written = write_frames(
                    frames,
                    flux_path,
                    args.out_dir,
                    keep_metadata=args.keep_metadata,
                )
                successes.append((flux_path, n, written))
                if not args.quiet:
                    for w in written:
                        print(f"  OK    {flux_path} -> {w} ({n} row(s))", flush=True)

    # ---- Summary ----------------------------------------------------------
    print()
    print("=" * 60)
    total = len(flux_paths)
    ok = len(successes)
    em = len(empties)
    fa = len(failures)
    print(f"Done. {ok} ok, {em} empty, {fa} failed, of {total} total.")

    if args.check_only and (em or fa):
        return 1
    if fa:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
