#!/usr/bin/env python3
"""
Orchestrator that rebuilds every Grafana dashboard in this project.

Run from the project root to regenerate all .panel.json and *_dashboard.json
artifacts after editing any .flux file or build script. Each per-dashboard
build script validates ASCII cleanliness; this script fails fast if any
sub-build fails.

Usage:
    python3 build_all.py              # rebuild only
    python3 build_all.py --verify     # rebuild + run each .flux against
                                      # the live InfluxDB and confirm it
                                      # returns rows (catches schema drift)

The --verify flag requires tools/influx_probe.py to be configured (see
.env.example). It runs after a successful rebuild; if any panel Flux comes
back empty or errors, this script exits non-zero.

To add a new dashboard, append its build script path to BUILD_SCRIPTS below.
"""
import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).parent.resolve()

BUILD_SCRIPTS = [
    ROOT / "Weather" / "Lightning"    / "build_lightning.py",
    ROOT / "Weather" / "Wind"         / "build_wind.py",
    ROOT / "Weather" / "Atmospheric"  / "build_atmospheric.py",
    ROOT / "Systems" / "Fleet"        / "build_fleet.py",
    ROOT / "Systems" / "Bobcat"       / "build_bobcat.py",
    ROOT / "Systems" / "Lion"         / "build_lion.py",
    ROOT / "Systems" / "Tiger"        / "build_tiger.py",
    ROOT / "KitchenSink"              / "build_kitchensink.py",
]

# Probe directories are excluded from --verify (they are discovery queries
# that may legitimately return zero rows on a quiet bucket).
VERIFY_EXCLUDE_DIRS = {
    ROOT / "Systems" / "_probes",
}


def run_builds() -> list:
    """Run every build script. Return the list of failing (relative) paths."""
    failures = []
    for script in BUILD_SCRIPTS:
        rel = script.relative_to(ROOT)
        # Force flush so the header lands before the subprocess output
        # (default buffering on a pipe would otherwise put headers last).
        print(f"\n=== Building {rel} ===", flush=True)
        if not script.exists():
            print(f"  SKIP: {script} does not exist", flush=True)
            failures.append(rel)
            continue
        result = subprocess.run(
            [sys.executable, "-u", str(script)],  # -u: unbuffered child too
            cwd=str(script.parent),
        )
        if result.returncode != 0:
            print(f"  FAIL: {rel} exited {result.returncode}", flush=True)
            failures.append(rel)
    return failures


def run_verify() -> int:
    """Run influx_probe.py --check-only against every .flux in the project.

    Returns the probe runner's exit code. Excludes _probes directories (those
    are discovery queries, not panel queries, and may legitimately be empty).
    """
    probe_script = ROOT / "tools" / "influx_probe.py"
    if not probe_script.exists():
        print(f"ERROR: {probe_script} not found.", flush=True)
        return 1

    flux_files = sorted(
        p for p in ROOT.rglob("*.flux")
        if not any(parent in VERIFY_EXCLUDE_DIRS for parent in p.parents)
    )
    if not flux_files:
        print("No .flux files found to verify.", flush=True)
        return 0

    print(f"\n=== Verifying {len(flux_files)} .flux file(s) against InfluxDB ===",
          flush=True)
    result = subprocess.run(
        [sys.executable, "-u", str(probe_script), "--check-only",
         *map(str, flux_files)],
        cwd=str(ROOT),
    )
    return result.returncode


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(
        description="Rebuild every Grafana dashboard in this project.",
    )
    p.add_argument(
        "--verify",
        action="store_true",
        help="After a successful build, run every panel Flux against the live "
             "InfluxDB to confirm it still returns rows. Requires "
             "tools/influx_probe.py to be configured (see .env.example).",
    )
    return p.parse_args()


def main() -> int:
    args = parse_args()
    failures = run_builds()

    print()
    print("=" * 60)
    if failures:
        print(f"Build done with {len(failures)} failure(s):")
        for f in failures:
            print(f"  - {f}")
        return 1
    print(f"Build done. {len(BUILD_SCRIPTS)} dashboard(s) rebuilt cleanly.")

    if args.verify:
        rc = run_verify()
        print()
        print("=" * 60)
        if rc == 0:
            print("Verify done. All panel Flux queries returned rows.")
        else:
            print(f"Verify FAILED (exit {rc}). See above for which files.")
        return rc

    return 0


if __name__ == "__main__":
    sys.exit(main())
