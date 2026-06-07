#!/usr/bin/env python3
"""
Tempest UDP broadcast listener.

The Tempest hub continuously broadcasts JSON messages on UDP port 50222 across
the local network. This script binds to that port, captures incoming packets,
and prints what it sees — useful for verifying which message types your hub
emits before deciding which Home Assistant entities are worth including in
InfluxDB.

USAGE
  python3 tempest_udp_listener.py [seconds_to_listen]

  Default is 120 seconds. Press Ctrl+C to stop early.

WHAT WE'RE LOOKING FOR
  Reference: https://weatherflow.github.io/Tempest/api/udp.html

  - evt_strike    -> Per-lightning-strike event. Payload:
                       {"type":"evt_strike", "evt":[<unix_ts>, <distance_km>, <energy>], ...}
                     If you see this, your hub IS broadcasting per-strike data
                     including the energy field. That's what we'd want for a
                     heatmap with strike-uncertainty bar heights.

  - obs_st        -> Every-minute Tempest observation bundle (24-element array
                     including air temp, wind, pressure, rain, lightning).

  - rapid_wind    -> 3-second wind speed + direction. Useful for the wind panel
                     later — much higher cadence than the entities currently in
                     Influx.

  - hub_status,
    device_status -> Battery, signal, uptime diagnostics.

RUNNING NOTES
  - Run on any machine on the same LAN/broadcast domain as your Tempest hub.
  - Home Assistant's Tempest integration also binds UDP/50222. On Linux,
    SO_REUSEADDR + SO_REUSEPORT (set below) let multiple processes share the
    port; on macOS this works in most cases but is less reliable. If you get
    "Address already in use", run from a machine that isn't running HA, or
    briefly stop the HA Tempest integration.
  - Lightning events are rare. To confirm evt_strike specifically, run this
    during or just after a thunderstorm; outside storms expect a steady diet
    of rapid_wind + obs_st.
  - This script does NOT send anything; it only listens.
"""

import json
import socket
import sys
import time
from collections import Counter

UDP_PORT = 50222
DEFAULT_SECONDS = 120


def main() -> int:
    # Force line-buffered stdout so `python3 tempest_udp_listener.py N > log`
    # writes to the file as events arrive, instead of waiting for a full
    # block buffer to fill (which can take many minutes on quiet days).
    try:
        sys.stdout.reconfigure(line_buffering=True)
    except AttributeError:
        pass  # Python < 3.7 fallback; rare on modern systems.

    seconds = int(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_SECONDS

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    try:
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT, 1)
    except (AttributeError, OSError):
        pass  # SO_REUSEPORT not supported here; SO_REUSEADDR is usually enough.

    try:
        sock.bind(("", UDP_PORT))
    except OSError as e:
        print(f"Could not bind UDP {UDP_PORT}: {e}", file=sys.stderr)
        print("Likely another process (Home Assistant?) is bound. Run from a "
              "different machine, or briefly stop HA's Tempest integration.",
              file=sys.stderr)
        return 1

    sock.settimeout(5.0)
    print(f"Listening on UDP {UDP_PORT} for {seconds}s. Ctrl+C to stop early.\n")

    deadline = time.time() + seconds
    seen: Counter = Counter()
    first_payload: dict = {}

    try:
        while time.time() < deadline:
            try:
                data, addr = sock.recvfrom(8192)
            except socket.timeout:
                continue

            try:
                msg = json.loads(data.decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError):
                print(f"[non-JSON from {addr[0]}] {data!r}")
                continue

            mtype = msg.get("type", "<unknown>")
            seen[mtype] += 1

            # Print every evt_* (rare and interesting) and the FIRST sample of
            # each routine type. Suppress repeats to keep the log readable.
            if mtype.startswith("evt_"):
                print(f"--- {mtype} #{seen[mtype]} from {addr[0]} ---")
                print(json.dumps(msg, indent=2))
                print()
            elif seen[mtype] == 1:
                print(f"--- first {mtype} from {addr[0]} ---")
                print(json.dumps(msg, indent=2))
                print()
                first_payload[mtype] = msg
    except KeyboardInterrupt:
        print("\nStopped by user.")
    finally:
        sock.close()

    print("\n=== Message type summary ===")
    for mtype, count in seen.most_common():
        print(f"  {mtype:<16} {count}")

    print()
    if "evt_strike" in seen:
        print("evt_strike WAS broadcast in this window. Look above for the full")
        print("payload — the third element of `evt` is the strike's energy.")
    else:
        print("No evt_strike during this window. That's expected outside of")
        print("storms — it does NOT mean your hub can't emit them. Re-run during")
        print("active lightning to confirm the per-strike payload format.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
