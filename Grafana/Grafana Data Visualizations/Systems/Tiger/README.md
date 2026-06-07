# Tiger -- SNMP scraping from Bobcat

Tiger (Synology DS1819+, DSM 7.3.2-86009 Update 3, 8 drives) is monitored
**from bobcat** via SNMP rather than running Telegraf directly on the
NAS. SynoCommunity de-listed Telegraf from their main package source,
and the .spk artifacts on their GitHub releases are no longer published
for current DSM versions on the denverton arch. Rather than wrestle with
manual SPK builds or a Docker-on-NAS install, we extend bobcat's
existing Telegraf to scrape tiger over the LAN.

Tiger's existing Home Assistant -> InfluxDB bridge (writing to the
`homeassistant` bucket) is **unchanged** by this setup -- the new SNMP
pipeline writes into the `systems` bucket in parallel. Decommission HA's
Tiger reporting later, once you've confirmed a few days of clean SNMP
data.

## Architecture

```
   ynwa (work laptop, Box sync)            bobcat (192.168.0.201)
   +--------------------------+            +----------------------------+
   |  Box/Grafana/.../Tiger/  |            |  Telegraf service           |
   |    tiger_snmp.conf  -----|---scp----->|    /usr/local/etc/          |
   |                          |            |      telegraf.d/            |
   |                          |            |      tiger_snmp.conf        |
   +--------------------------+            |                             |
                                           |  reads SNMP every 30s   ----|--+
                                           +-----------------------------+  |
                                                                            |
                                                            UDP/161         |
                                                                            v
                                                       tiger (192.168.0.200)
                                                       +-----------------+
                                                       |  DSM 7.3.2      |
                                                       |  SNMPv2c daemon |
                                                       |  DS1819+        |
                                                       +-----------------+
```

Telegraf on bobcat already writes to InfluxDB on localhost. The SNMP
input block tags everything with `machine=tiger,host=tiger,role=nas,
os=dsm` -- overriding bobcat's own global `machine=bobcat` tag for these
specific metrics -- so the data appears in InfluxDB exactly as if
Telegraf were running on tiger itself.

## 0. Prereqs (already done in prior steps)

- Bobcat has Telegraf running, writing to the `systems` bucket. Verified
  by `influx query --file Systems/Bobcat/verify_bobcat.flux --raw`.
- Tiger has SNMP enabled via Control Panel -> Terminal & SNMP -> SNMPv2c
  with community string `tiger_local`. Verified via `netstat -tunl |
  grep ':161'` on tiger.
- Tiger has SSH enabled (we don't actually need SSH for the SNMP scrape
  itself, but it's useful for diagnostics).

## 1. Smoke-test SNMP from bobcat

Before deploying any config, prove that bobcat can actually reach tiger's
SNMP daemon. SSH to bobcat first.

Install net-snmp tools if not already (Homebrew):

```bash
brew install net-snmp
```

Then probe tiger from bobcat:

```bash
# Single OID -- model name
snmpget -v2c -c tiger_local 192.168.0.200 .1.3.6.1.4.1.6574.1.5.1.0
# Expect: SNMPv2-SMI::enterprises.6574.1.5.1.0 = STRING: "DS1819+"

# Walk the drive table (8 rows on DS1819+)
snmpwalk -v2c -c tiger_local 192.168.0.200 .1.3.6.1.4.1.6574.2.1.1.6
# Expect: 8 lines of disk temps (in deg C), e.g.:
#   SNMPv2-SMI::enterprises.6574.2.1.1.6.0 = INTEGER: 32
#   SNMPv2-SMI::enterprises.6574.2.1.1.6.1 = INTEGER: 34
#   ...

# Walk the RAID/volume table
snmpwalk -v2c -c tiger_local 192.168.0.200 .1.3.6.1.4.1.6574.3.1.1.2
# Expect: one row per RAID array + one per volume
```

If any of these timeout or return "no response from host", the issue is
either (a) tiger's firewall blocking SNMP UDP (Control Panel -> Security
-> Firewall), (b) wrong community string, or (c) SNMP not actually
enabled. Fix before continuing.

## 2. Add the SNMP community string to bobcat's env

The community string lives in `tiger_snmp.conf` as `$SNMP_COMMUNITY_TIGER`
to keep it out of Box's cloud sync. Add it to bobcat's launchd plist
EnvironmentVariables, alongside the InfluxDB token already there.

```bash
# On bobcat, edit the plist
PLIST="/usr/local/opt/telegraf/homebrew.mxcl.telegraf.plist"
sudo nano "$PLIST"
```

Find the existing `EnvironmentVariables` dict (the one we added earlier
with `INFLUX_TOKEN` / `INFLUX_ORG`). Add a third pair inside it:

```xml
<key>SNMP_COMMUNITY_TIGER</key>
<string>tiger_local</string>
```

The full dict should now look like:

```xml
<key>EnvironmentVariables</key>
<dict>
    <key>HOME</key>
    <string>/usr/local</string>
    <key>INFLUX_TOKEN</key>
    <string>...your-token...</string>
    <key>INFLUX_ORG</key>
    <string>38d7fb4795318714</string>
    <key>SNMP_COMMUNITY_TIGER</key>
    <string>tiger_local</string>
</dict>
```

Validate:

```bash
plutil -lint "$PLIST"
# Expect: ... OK
```

## 3. Deploy the SNMP config to bobcat

From **ynwa** push the new drop-in to bobcat:

```bash
SRC="/Users/ericwait/Library/CloudStorage/Box-Box/Claude/Grafana/Grafana Data Visualizations/Systems/Tiger"
BOBCAT_USER=ericwait
BOBCAT_HOST=192.168.0.201

scp "$SRC/tiger_snmp.conf" "${BOBCAT_USER}@${BOBCAT_HOST}:~/"
```

Then on **bobcat**:

```bash
# Telegraf reads /usr/local/etc/telegraf.d/ as well as the main config
ls /usr/local/etc/telegraf.d/

# Move the drop-in into place
mv ~/tiger_snmp.conf /usr/local/etc/telegraf.d/tiger_snmp.conf

# Restart Telegraf so it picks up both the new env var and the new conf
brew services restart telegraf
sleep 8
tail -25 /usr/local/var/log/telegraf.log
```

Watch for in the log:

- `Loaded inputs: ... snmp (6x) ...` (your existing inputs + 6 new SNMP
  blocks from this drop-in)
- No `E! [inputs.snmp] ... timeout` errors
- No `E! [inputs.snmp] ... no SNMP community` (would mean the env var
  didn't make it into Telegraf's environment)

Things that may show up and are fine:

- `inputs.snmp [...] noSuchInstance` for a few OIDs -> some MIB entries
  don't apply to your specific Synology model (e.g., no UPS attached).
  Harmless.
- `D! [inputs.snmp] ...` debug lines if you have debug enabled. Harmless.

## 4. Verify writes are landing

From **ynwa**:

```bash
cd "/Users/ericwait/Library/CloudStorage/Box-Box/Claude/Grafana/Grafana Data Visualizations"
influx query --file Systems/Tiger/verify_tiger.flux --raw > Systems/Tiger/verify_tiger.csv
wc -l Systems/Tiger/verify_tiger.csv
head -50 Systems/Tiger/verify_tiger.csv
```

Expected measurements (over the last 5 min, scoped to `machine=tiger`):

- `cpu` -- usage_user, usage_system, usage_idle
- `mem` -- total_kib, available_kib, free_kib, buffered_kib, cached_kib,
  swap_total_kib, swap_free_kib
- `system` -- load1, load5, load15, syno_status, syno_temperature,
  syno_power_status, syno_system_fan_status, syno_cpu_fan_status,
  syno_model, syno_serial, syno_version, syno_upgrade_available
- `net` -- bytes_recv, bytes_sent, err_in, err_out, drop_in, drop_out
  per interface (eth0/eth1/bond0/etc.)
- `disk` -- block_size, size_blocks, used_blocks per mount point
  (/volume1, /, ...)
- `synology_drive` -- type, status, temperature per drive (~8 rows)
- `synology_raid` -- status, free_size, total_size per volume/array
- `synology_smart` -- id, current, worst, threshold, raw, status per
  (drive, attribute) -- ~320 rows for 8 drives x ~40 SMART attrs

Total row count from the verify query: ~400+. If you see less than ~50,
something is wrong with the SNMP scrape -- check bobcat's log for
`inputs.snmp` errors.

## 5. Iterating on the config

After editing the local repo's `tiger_snmp.conf`:

```bash
# On ynwa
scp "$SRC/tiger_snmp.conf" "${BOBCAT_USER}@${BOBCAT_HOST}:~/"

# On bobcat
mv ~/tiger_snmp.conf /usr/local/etc/telegraf.d/tiger_snmp.conf
brew services restart telegraf
tail -f /usr/local/var/log/telegraf.log
```

## Common gotchas

- **macOS Sequoia Local Network permission (the big one).** On macOS 15
  (darwin24+), unsigned binaries launched via launchd (e.g., brew services)
  are silently denied outbound to RFC1918 addresses by the Local Network
  privacy gate. Telegraf will get `EPIPE / broken pipe` on UDP and
  `no route to host` on TCP for tiger -- BUT `snmpget` from the same
  shell works perfectly, and tcpdump shows zero outbound packets even
  trying.

  **First time you start Telegraf with the tiger SNMP block enabled, a
  Local Network permission prompt will appear on bobcat's desktop**
  ("Allow telegraf to find devices on local networks?"). Approve it.
  If you miss the prompt or it doesn't appear, log out and back in --
  it surfaces at session start. You can also pre-grant via
  System Settings -> Privacy & Security -> Local Network.

  Symptoms to recognize:
  - SNMP works from `snmpget` in your shell on bobcat
  - SNMP fails with EPIPE / no route to host from Telegraf
  - tcpdump shows no outbound packets from Telegraf
  - Disabling macOS Application Firewall does nothing
  - ad-hoc codesigning and SessionCreate=true don't help

  Once approved, the permission persists across Telegraf restarts and
  reboots. The fix is one-shot.

- **InfluxDB 422 field type conflicts.** SNMP returns CPU percentages
  as INTEGER and load averages as STRING; bobcat/lion's native
  inputs.cpu / inputs.system write FLOAT. InfluxDB 2.x enforces single
  type per (measurement, field), so without conversion every tiger
  `cpu.usage_user` write fails. Fix is already in tiger_snmp.conf as
  two scoped `[[processors.converter]]` blocks (namepass + tagpass
  machine=tiger), but if you add more SNMP fields that conflict with
  Telegraf-native ones, extend the converter's float = [...] list.

- **SNMP timeout errors during the synology_smart scrape.** The SMART
  table is large (~320 rows). On a busy NAS, the 10s timeout may not be
  enough. Bump `timeout = "10s"` -> `"30s"` on the table's parent
  `[[inputs.snmp]]` block, or drop the synology_smart sub-block entirely.

- **`raidStatus = 11` (degrade) or `12` (crashed).** This is the alarm
  worth caring about. Anything 2-10 is in-progress activity (repair,
  scrub, expand) -- noisy but not a problem.

- **`diskTemperature = -1`.** SSDs and some drives don't expose SMART
  temp. Filter `temperature > 0` in panel queries.

- **mem values in KiB, not bytes.** Tiger's mem fields use the
  UCD-SNMP-MIB convention (kibibytes); bobcat/lion's mem fields use
  Telegraf-native bytes. Fleet panels need to handle the unit mismatch
  -- typically by multiplying tiger's mem fields by 1024 in Flux, or
  by computing percentages (which are unit-agnostic).

- **Synology SNMP daemon restarts.** If you change SNMP settings in
  DSM Control Panel, the daemon restarts and SNMP queries fail briefly.
  Telegraf will retry on the next interval and recover automatically.

- **SNMPv3 upgrade.** When you're ready to tighten security:
    1. Configure SNMPv3 in DSM (Control Panel -> Terminal & SNMP ->
       SNMP tab).
    2. Add the v3 credentials to bobcat's plist env vars
       (`SNMP_USER`, `SNMP_AUTH_PASS`, `SNMP_PRIV_PASS`).
    3. Edit `tiger_snmp.conf`: bump `version = 2` -> `3`, replace
       `community = "$SNMP_COMMUNITY_TIGER"` with `sec_name`,
       `auth_protocol`, `auth_password`, `priv_protocol`, `priv_password`
       on every `[[inputs.snmp]]` block.

## Why not run Telegraf directly on tiger?

History trail for future-me / future-you:

1. **Original plan**: install via SynoCommunity Package Center catalog.
   Telegraf was removed from the catalog at some point in 2024-2025.
2. **Plan B**: download .spk from SynoCommunity's GitHub releases.
   Telegraf builds are no longer published there for current DSM
   versions on the denverton arch.
3. **Plan C** (this file): scrape via SNMP from bobcat. Tradeoffs:
   - No per-process / Docker container data on tiger (procstat,
     inputs.docker not available).
   - All metrics flow through one extra LAN hop, but it's all internal
     and bobcat is already the DB host.
   - Single Telegraf install to maintain (bobcat's), not two.
   - SNMP MIB OIDs are stable across DSM upgrades.

If a future DSM 7.x release reinstates a maintained Telegraf package,
we can pivot back -- the SNMP config in this folder makes a good
historical reference point either way.
