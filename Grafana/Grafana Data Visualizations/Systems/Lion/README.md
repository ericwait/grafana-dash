# Lion — Telegraf setup (Windows 11)

Telegraf runs as a Windows service on Lion and writes system metrics to the
`systems` bucket in InfluxDB every 10 seconds. Replaces the (silent) Home
Assistant system_monitor integration.

**Hardware:** Alienware x17 R1 — gaming laptop with NVIDIA Optimus hybrid GPU
(Intel iGPU + NVIDIA RTX dGPU). The config accounts for this:

- `nvidia_smi` errors gracefully when the dGPU is deep-slept; `win_gpu_engine`
  covers both adapters through WDDM as a fallback.
- `Win32_Battery` WMI query tracks charge %, runtime estimate, AC vs DC.
- Thermal-throttling diagnostics (LibreHardwareMonitor CPU temps + clock
  behavior counters) are first-class, not optional.

## 0. One-time InfluxDB setup

In the InfluxDB UI on the machine running InfluxDB:

1. **Create the bucket** — Data → Buckets → **Create Bucket** → name
   `systems`. Pick a retention policy; 30 days is a sensible default for
   10s-cadence host metrics (about 260K points/day per host, well under
   InfluxDB OSS comfort zone).

2. **Mint a write-scoped token** — Data → API Tokens → **Generate API
   Token → Custom API Token**. Grant **Write** to bucket `systems`. No read
   needed. Copy the token immediately — InfluxDB only shows it once.

3. **Note your org name** — Data → Organizations. You'll need the exact
   string (not the org ID).

## 1. Install Telegraf + create the stable path junction

Lion uses the WinGet-installed Telegraf build, which lives under the user's
LocalAppData in a version-pinned folder
(`...\WinGet\Packages\InfluxData.Telegraf_..._8wekyb3d8bbwe\telegraf-1.36.3\`).
Because the version is baked into the path, every `winget upgrade` would
break absolute references in `telegraf.conf` and the service registration.

We solve that by making **one** version-pinned path (the junction creation
step below) and using the **stable junction** `C:\ProgramData\telegraf\bin`
everywhere else. On a future upgrade, only the junction step needs to be
redone.

```powershell
# Run in elevated PowerShell.

# 1. Install Telegraf via WinGet (skip if already installed).
winget install --id InfluxData.Telegraf

# 2. Set up the stable directory + log folder.
New-Item -ItemType Directory -Path "C:\ProgramData\telegraf" -Force | Out-Null

# 3. Find the WinGet-installed Telegraf folder and create the junction.
#    The `Sort -Descending | Select -First 1` picks the newest installed
#    version if WinGet keeps multiple side by side.
$wingetRoot   = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\InfluxData.Telegraf_Microsoft.Winget.Source_8wekyb3d8bbwe"
$telegrafVer  = (Get-ChildItem $wingetRoot -Directory |
                 Where-Object Name -like "telegraf-*" |
                 Sort-Object Name -Descending |
                 Select-Object -First 1).FullName
cmd /c mklink /J "C:\ProgramData\telegraf\bin" "$telegrafVer"
```

Verify the junction works:

```powershell
& "C:\ProgramData\telegraf\bin\telegraf.exe" --version
```

Should print the Telegraf version. From this point on every path in this
README uses `C:\ProgramData\telegraf\bin\...` -- never the WinGet path
directly.

## 1b. Install prerequisites for the optional inputs

The Lion config relies on three external tools for the deeper sensor coverage.
Skip any you don't want; the corresponding `[[inputs.*]]` block in
`telegraf.conf` will log a benign error on each tick and not break anything
else.

### LibreHardwareMonitor — CPU/GPU/motherboard temperatures, power, fans

Windows doesn't expose CPU temperatures through a built-in API. LHM does the
chip-level reading and re-publishes everything through a local HTTP server
that a small PowerShell helper turns into Telegraf line protocol.

**Why HTTP, not WMI:** Originally configured for the `inputs.win_wmi` path
against `root\LibreHardwareMonitor`. That namespace requires LHM to register
itself with admin rights AND to have the "WMI Provider Enabled" option
toggled on; on Lion this combination refused to register. The HTTP server
path is simpler: no admin needed, no namespace registration, just a
localhost endpoint.

```powershell
# Download the latest release ZIP from GitHub. Adjust version as needed.
$lhmUrl = "https://github.com/LibreHardwareMonitor/LibreHardwareMonitor/releases/download/v0.9.4/LibreHardwareMonitor-net472.zip"
Invoke-WebRequest -Uri $lhmUrl -OutFile "$env:TEMP\LibreHardwareMonitor.zip"
Expand-Archive -Path "$env:TEMP\LibreHardwareMonitor.zip" `
  -DestinationPath "C:\Program Files\LibreHardwareMonitor" -Force
```

Then **launch `LibreHardwareMonitor.exe`** and set:

- **Options -> "Run on Windows Startup"** -- so it survives reboots.
- **Options -> "Minimize on Close"** and **"Start Minimized"** -- so it
  lives in the system tray.
- **Options -> "Run Web Server"** -- starts the local HTTP server on port
  8085 by default. (LHM does *not* need to run as admin for the web server,
  though admin gets you a few more SuperIO sensors readable from the chip
  set; non-admin still gets CPU package + per-core temps, GPU, and drives.)

Verify the HTTP endpoint is up:

```powershell
Invoke-RestMethod -Uri "http://localhost:8085/data.json" |
  Select-Object -ExpandProperty Children |
  Select-Object Text
```

You should see one row with the machine name (e.g., "Lion"). If it errors
with connection refused, LHM either isn't running or the Web Server option
is off.

**Deploy the helper script.** Copy
`Systems/Lion/lhm_to_lineprotocol.ps1` from this repo to:

```
C:\ProgramData\telegraf\bin\lhm_to_lineprotocol.ps1
```

(That's writing through the junction into the WinGet folder -- works
transparently.)

Telegraf's `[[inputs.exec]]` block in `telegraf.conf` calls it every tick.
Test the helper standalone before relying on Telegraf -- you should see
line-protocol output:

```powershell
powershell -ExecutionPolicy Bypass `
  -File "C:\ProgramData\telegraf\bin\lhm_to_lineprotocol.ps1" |
  Select-Object -First 5
```

Expected output looks like:

```
lhm,hardware=Intel_Core_i9-11980HK,group=Temperatures,sensor=CPU_Package,type=Temperature value=47.0
lhm,hardware=Intel_Core_i9-11980HK,group=Temperatures,sensor=CPU_Core_#1,type=Temperature value=42.0
...
```

### smartmontools — drive SMART data

Required for the `[[inputs.smart]]` input that exposes per-drive temperature,
reallocated sectors, read errors, and power-on hours.

```powershell
winget install --id smartmontools.smartmontools
```

Confirm install:

```powershell
& "C:\Program Files\smartmontools\bin\smartctl.exe" --scan
```

That should list every drive (e.g., `/dev/sda -d ata`). If the binary lives
elsewhere, update `path_smartctl` in `telegraf.conf`.

### Service-status monitoring -- customize the list

The `[[inputs.win_services]]` block in `telegraf.conf` ships with only
`Spooler` (always present, harmless placeholder). To track real services on
Lion, find their internal names with:

```powershell
Get-Service | Select-Object Name, DisplayName, Status | Out-GridView
```

Then uncomment and edit the `service_names = [...]` list in `telegraf.conf`
to match. Common picks: Docker Desktop Service, Tailscale, PlexUpdateService.

## 2. Drop in the config

Copy `Systems/Lion/telegraf.conf` from this repo to:

```
C:\ProgramData\telegraf\bin\telegraf.conf
```

(Overwrites the default that ships with Telegraf, via the junction.)

## 3. Set the three required environment variables

Telegraf reads `$INFLUX_URL`, `$INFLUX_TOKEN`, `$INFLUX_ORG` from process
environment at startup. Set them as **system** environment variables so
Telegraf picks them up when running as a service:

```powershell
# Run in elevated PowerShell
[Environment]::SetEnvironmentVariable("INFLUX_URL",   "http://homeassistant.local:8086", "Machine")
[Environment]::SetEnvironmentVariable("INFLUX_TOKEN", "PASTE_THE_TOKEN_HERE",            "Machine")
[Environment]::SetEnvironmentVariable("INFLUX_ORG",   "your-org-name",                   "Machine")
```

(Substitute your actual URL, token, and org. The `"Machine"` scope makes them
available to services like Telegraf, not just your interactive shell.)

If you'd rather keep the token out of the registry-backed env-var store,
the alternative is to put literal values into `telegraf.conf` — fine for a
single-machine setup, but less hygienic.

## 4. Install + start the service

The service registration points at the junction, so we never need to update
it on a Telegraf upgrade -- just re-point the junction.

Telegraf 1.36+ replaced the old `--service install` flag with a `service`
subcommand. Use the subcommand form:

```powershell
cd "C:\ProgramData\telegraf\bin"

# Install as a Windows service (registers in Services.msc)
.\telegraf.exe service install --config "C:\ProgramData\telegraf\bin\telegraf.conf"

# Start it
.\telegraf.exe service start

# Or via sc.exe
# sc.exe start telegraf
```

If you previously installed the service with the old `--service install`
flag (and got the deprecation warning), the service was still registered --
you can leave it as-is or uninstall+reinstall cleanly:

```powershell
.\telegraf.exe service uninstall
.\telegraf.exe service install --config "C:\ProgramData\telegraf\bin\telegraf.conf"
.\telegraf.exe service start
```

Verify the service is running:

```powershell
Get-Service telegraf | Select-Object Status, StartType
```

Logs land in `C:\ProgramData\telegraf\telegraf.log`. Tail with:

```powershell
Get-Content C:\ProgramData\telegraf\telegraf.log -Tail 50 -Wait
```

You should see lines like `D! [agent] Successfully connected to outputs.influxdb_v2`.

## 5. Verify data is arriving

On the machine that has the `influx` CLI configured for your InfluxDB:

```bash
cd "~/Library/CloudStorage/Box-Box/Claude/Grafana/Grafana Data Visualizations"
influx query --file Systems/Lion/verify_lion.flux --raw > Systems/Lion/verify_lion.csv
```

Open the CSV — there should be a row per (measurement, field) pair Telegraf
is writing, with point counts from the last 5 minutes. Expect at least:

- `cpu`        — usage_active, usage_user, usage_system, usage_idle
- `mem`        — used_percent, available, total
- `swap`       — used, free
- `disk`       — used_percent, used, free, total (per drive letter)
- `diskio`     — read_bytes, write_bytes, reads, writes
- `net`        — bytes_recv, bytes_sent (per interface)
- `system`     — load1, load5, load15, n_users, uptime
- `processes`  — total, running, sleeping
- `nvidia_smi` — temperature_gpu, utilization_gpu, memory_used (if NVIDIA driver present)
- `win_gpu_engine` — per-(adapter, engine) Utilization Percentage
- `win_gpu_adapter_memory` — Dedicated Usage / Shared Usage / Total Committed

## 6. Iterate on the config

Edit `telegraf.conf`, then:

```powershell
sc.exe stop telegraf
sc.exe start telegraf
```

Watch the log file for errors. Most common gotchas:

- **Wrong nvidia-smi path** — check `C:/Windows/System32/nvidia-smi.exe` vs
  `C:/Program Files/NVIDIA Corporation/NVSMI/nvidia-smi.exe`. If neither
  exists, install/update the NVIDIA driver.
- **Token has read-only scope** — write fails silently in logs as 401.
  Re-mint with Write scope.
- **Firewall blocks outbound to InfluxDB** — `Test-NetConnection homeassistant.local -Port 8086`
  should return TcpTestSucceeded: True.

## 7. After a `winget upgrade --id InfluxData.Telegraf`

WinGet drops the new Telegraf release into a new versioned folder
(`telegraf-1.37.0`, etc.) and leaves the old one orphaned. Because
everything in this project references the junction
`C:\ProgramData\telegraf\bin`, the only thing you need to do is re-point
that junction at the new folder.

```powershell
# Elevated PowerShell.
sc.exe stop telegraf

# Remove the old junction (this only removes the junction itself, not
# the WinGet folder it points at).
Remove-Item "C:\ProgramData\telegraf\bin" -Recurse -Force

# Find the newest WinGet-installed Telegraf folder and re-point the junction.
$wingetRoot  = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\InfluxData.Telegraf_Microsoft.Winget.Source_8wekyb3d8bbwe"
$telegrafVer = (Get-ChildItem $wingetRoot -Directory |
                Where-Object Name -like "telegraf-*" |
                Sort-Object Name -Descending |
                Select-Object -First 1).FullName
cmd /c mklink /J "C:\ProgramData\telegraf\bin" "$telegrafVer"

# Copy your config + helper back into the new folder
# (WinGet ships a fresh default telegraf.conf with the new version, which
# will have replaced your custom one inside the new versioned folder).
Copy-Item -Path "<path-to-your-repo>\Systems\Lion\telegraf.conf"             `
          -Destination "C:\ProgramData\telegraf\bin\telegraf.conf" -Force
Copy-Item -Path "<path-to-your-repo>\Systems\Lion\lhm_to_lineprotocol.ps1"   `
          -Destination "C:\ProgramData\telegraf\bin\lhm_to_lineprotocol.ps1" -Force

sc.exe start telegraf
```

Notice the service registration itself does **not** need to be reinstalled
-- it still points at `C:\ProgramData\telegraf\bin\telegraf.exe`, which now
resolves through the new junction to the newly upgraded binary.
