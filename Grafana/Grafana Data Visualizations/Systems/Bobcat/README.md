# Bobcat — Telegraf setup (macOS Intel)

Telegraf runs via `brew services` on bobcat and writes system metrics to the
`systems` bucket in InfluxDB **on localhost** (no LAN round-trip — bobcat
is the InfluxDB host).

**Hardware:** Intel MacBook, 10 Gbit NIC, 2× NVMe, Drobo DAS, runs Docker
containers (InfluxDB, Grafana, Immich server) plus a HAOS VM. The config
accounts for the Docker-host + VM-host + 10G-NIC nature:

- `inputs.docker` collects per-container CPU/mem/net/blkio for everything
  running in Docker.
- `inputs.ping` against 8.8.8.8 catches end-to-end connectivity loss on
  the 10 Gbit NIC. Combined with `inputs.net`'s `err_*` / `drop_*` packet
  counters, that's how we surface a flapping NIC.
- `inputs.procstat` blocks for the four common Mac VM runtimes — keep
  whichever block matches your HAOS hypervisor.
- `mac_temps.sh` exec helper wraps `iSMC` for SMC sensor coverage.

## 0. One-time InfluxDB prep

Already done as part of the lion setup — the `systems` bucket exists and
you have a write-scoped token. We'll reuse the same token here (or mint a
bobcat-specific one for hygiene).

## 1. Install Telegraf + dependencies

```bash
# Telegraf itself
brew install telegraf

# Drive SMART data
brew install smartmontools

# Apple SMC sensors via iStats (Ruby gem).
# Note: macOS Sequoia's CommandLineTools SDK no longer ships matching
# headers for system Ruby 2.6, so C extensions fail to build against
# /usr/bin/ruby. Install Homebrew Ruby instead -- self-contained.
brew install ruby

# Put Homebrew Ruby + its gem bin dir on PATH (gem-installed binaries
# land in `gem environment gemdir`/bin, not Ruby's own bin).
echo 'export PATH="/usr/local/opt/ruby/bin:$(/usr/local/opt/ruby/bin/gem environment gemdir)/bin:$PATH"' >> ~/.zshrc
exec zsh

# Sanity check -- both should resolve under /usr/local, not /usr/bin
which ruby
which gem

# Install iStats. No sudo: Homebrew owns its own prefix.
gem install iStats

# Optional but recommended -- expose the full ~50-sensor "Extra Stats"
# section (per-core, GPU, heatpipe, palm rest, AirPort, etc.). Without
# this, iStats only reports CPU temp + fans + battery.
istats scan
istats enable all

# Verify each tool
telegraf --version
/usr/local/bin/smartctl --version
istats | head -20
```

The last command should show CPU temp, fan speeds, battery state, and
(after `enable all`) a tall list of `TC0P CPU 0 Proximity temp: ...`
style extras. If `istats` errors with a Ruby-related message, double
check that `which ruby` points at `/usr/local/opt/ruby/bin/ruby`, NOT
`/usr/bin/ruby`.

## 2. Drop in the config

Copy `Systems/Bobcat/telegraf.conf` from this repo to:

```
/usr/local/etc/telegraf.conf
```

Then create the helpers directory and copy the temp helper:

```bash
mkdir -p /usr/local/etc/telegraf.d/helpers
cp "<path-to-repo>/Systems/Bobcat/mac_temps.sh" \
   /usr/local/etc/telegraf.d/helpers/mac_temps.sh
chmod +x /usr/local/etc/telegraf.d/helpers/mac_temps.sh
```

Verify the helper produces line protocol:

```bash
/usr/local/etc/telegraf.d/helpers/mac_temps.sh | head -10
```

Expected output (iStats with `enable all` produces ~50 lines):

```
mac_smc,group=temperature,sensor=cpu value=61.0
mac_smc,group=fan,sensor=fan0 value=2175
mac_smc,group=fan,sensor=fan1 value=2012
mac_smc,group=temperature,sensor=battery value=34.89
mac_smc,group=battery,sensor=cycles value=202
mac_smc,group=battery,sensor=current_charge_mah value=4490
mac_smc,group=battery,sensor=max_charge_mah value=5929
mac_smc,group=battery,sensor=design_capacity_mah value=7336
mac_smc,group=temperature,sensor=TC0P value=61.0
mac_smc,group=temperature,sensor=Th1H value=58.19
mac_smc,group=temperature,sensor=TG0P value=60.5
...
```

If the helper prints nothing, iStats isn't installed or isn't on the
hard-coded path (`/usr/local/opt/ruby/bin/istats`) — re-check step 1
and confirm `which istats` resolves there.

## 3. Allow passwordless sudo for smartctl

`inputs.smart` needs root on macOS to read drives directly. Rather than
running all of Telegraf as root, grant just `smartctl` passwordless sudo:

```bash
# As your user, with admin rights
sudo visudo -f /etc/sudoers.d/telegraf-smart
```

Add this single line (replace `<your-username>` with your macOS account):

```
<your-username> ALL=(ALL) NOPASSWD: /usr/local/bin/smartctl
```

Save and exit. Test:

```bash
sudo -n /usr/local/bin/smartctl --scan
```

Should list drives without prompting for password.

## 4. Set Telegraf environment variables

`brew services` runs Telegraf as your user, but launchd doesn't inherit
shell env vars (`~/.zshrc` doesn't run for services). Set them
explicitly in the Telegraf launch agent plist:

```bash
# Find the plist
PLIST="$HOMEBREW_PREFIX/opt/telegraf/homebrew.mxcl.telegraf.plist"
# Or on Intel default:
# PLIST="/usr/local/opt/telegraf/homebrew.mxcl.telegraf.plist"
ls -l "$PLIST"
```

Edit it (use `sudo nano` or your editor of choice) and add an
`EnvironmentVariables` dict before the closing `</dict>`:

```xml
<key>EnvironmentVariables</key>
<dict>
    <key>INFLUX_TOKEN</key>
    <string>PASTE_YOUR_TOKEN_HERE</string>
    <key>INFLUX_ORG</key>
    <string>38d7fb4795318714</string>
</dict>
```

(URL is hard-coded to `http://localhost:8086` in the config since bobcat
IS the InfluxDB host. The bucket name is hard-coded too. Only the token
and org need to come from env vars.)

## 5. Start the service

```bash
brew services start telegraf
brew services list | grep telegraf
```

Want `Status: started`. Watch the log:

```bash
tail -f /usr/local/var/log/telegraf.log
```

Look for:

- `Starting Telegraf 1.36.x`
- `Loaded inputs:` listing cpu, disk, docker, exec, ping, procstat, smart, ...
- `Loaded outputs: influxdb_v2`
- No persistent `E!` (error) lines

## 6. Verify writes are landing

From `[ynwa]`:

```bash
cd "~/Library/CloudStorage/Box-Box/Claude/Grafana/Grafana Data Visualizations"
influx query --file Systems/Bobcat/verify_bobcat.flux --raw > Systems/Bobcat/verify_bobcat.csv
```

Open the CSV. Expect ~150+ rows covering cpu / mem / disk / diskio / net /
system / processes / ping / docker_container_* / smart_device /
smart_attribute / mac_smc / procstat / internal_*.

## 7. Iterating on the config

After editing `/usr/local/etc/telegraf.conf`:

```bash
brew services restart telegraf
tail -f /usr/local/var/log/telegraf.log
```

## Common gotchas on macOS

- **iSMC returns nothing for some sensors.** Apple's SMC keys vary by Mac
  model. Run `iSMC -l` to see what bobcat exposes — adjust the helper if
  needed.
- **`inputs.docker` permission denied.** Docker Desktop's socket is
  usually 666 or owned by your user. If not: `chmod 666 /var/run/docker.sock`
  (Docker Desktop will preserve this on restart).
- **Multiple Mac VM runtimes installed.** All four procstat blocks
  (Parallels / VMware / VirtualBox / QEMU) emit zero rows if their
  process isn't running — no harm. Comment out the unused ones if the
  log noise bothers you.
- **`brew services` started but Telegraf logs nothing.** Check the plist
  edit in step 4 — a malformed XML will silently prevent launchd from
  starting the service.
- **`smart_device` shows `exit_status > 0`.** The drive returned a SMART
  error or the helper couldn't read it. Run `sudo smartctl -a /dev/disk0`
  manually to see the actual issue.
