# =============================================================================
# lhm_to_lineprotocol.ps1
# =============================================================================
# Fetches the LibreHardwareMonitor web server's /data.json endpoint, recurses
# the nested sensor tree, and emits one Telegraf line-protocol record per
# leaf sensor reading on stdout.
#
# Telegraf calls this via [[inputs.exec]] with data_format = "influx".
#
# Why a script and not inputs.http + json_v2:
#   LHM's /data.json is a recursive tree: { Children: [ { Children: [ ... ] } ] }
#   The depth depends on which hardware is present (CPU has Temperatures ->
#   Package + Core1..N; GPU has Temperatures -> GPU; mainboard has its own
#   SuperIO layout; etc). Telegraf's json_v2 parser uses gjson paths that
#   don't recurse dynamically, so we'd need a separate parser block per
#   sensor type per hardware. A 30-line PowerShell walk handles it once.
#
# Sensor leaves look like:
#   { "id": 7, "Text": "CPU Package", "Min": "33.0 .C", "Value": "47.0 .C",
#     "Max": "62.0 .C", "Type": "Temperature", "Children": [] }
# where "Value" is a string with a numeric portion and a unit suffix. The
# unit characters vary (degree symbol, slashes); we parse the leading number
# and leave the unit interpretation to dashboard panels (LHM defaults to SI;
# temperature can be switched to Fahrenheit in LHM's Options menu).
#
# Tags emitted per series:
#   hardware  -- e.g. "Intel Core i9-11980HK", "NVIDIA GeForce RTX 3080"
#   group     -- e.g. "Temperatures", "Clocks", "Load", "Voltages", "Fans"
#   sensor    -- the leaf Text (e.g. "CPU Package", "GPU Core")
#   type      -- LHM's Type field: Temperature, Load, Clock, Voltage, Fan,
#                Power, Throughput, Level, Factor, Data, SmallData, Control
#
# Field:
#   value     -- the parsed numeric reading (float)
#
# Run standalone to inspect output:
#   powershell.exe -ExecutionPolicy Bypass -File lhm_to_lineprotocol.ps1
# =============================================================================

param(
    [string]$Url     = "http://localhost:8085/data.json",
    [int]   $TimeoutSec = 5
)

# Escape characters that have meaning in line protocol tag values: commas,
# spaces, equals signs. Telegraf will choke on unescaped instances.
function Escape-Tag {
    param([string]$Value)
    if ($null -eq $Value -or $Value -eq "") { return "unknown" }
    return $Value -replace '[,= ]', '_'
}

# Walk the tree depth-first; emit a line for every leaf with a numeric Value.
function Walk-Sensors {
    param(
        [object]   $Node,
        [string[]] $Path = @()
    )

    if ($Node.Children -and $Node.Children.Count -gt 0) {
        foreach ($child in $Node.Children) {
            Walk-Sensors -Node $child -Path ($Path + @($child.Text))
        }
        return
    }

    # Leaf -- must have a Value to be useful. Skip nodes with empty Value or
    # placeholder dashes ("- .C" appears when a sensor is unplugged/inactive).
    if (-not $Node.Value) { return }
    $rawVal = [string]$Node.Value
    if (-not ($rawVal -match '^\s*(-?\d+(\.\d+)?)')) { return }
    $numeric = [double]$Matches[1]

    # Path is built from each Children edge:
    #   [ root_text, computer_text, hardware_text, group_text, sensor_text ]
    # Slot indexes 2 (hardware) and 3 (group) are stable for LHM trees.
    $hardware = if ($Path.Count -ge 3) { $Path[2] } else { "unknown" }
    $group    = if ($Path.Count -ge 4) { $Path[3] } else { "unknown" }
    $sensor   = $Node.Text
    $type     = if ($Node.Type) { [string]$Node.Type } else { "unknown" }

    $tagHardware = Escape-Tag $hardware
    $tagGroup    = Escape-Tag $group
    $tagSensor   = Escape-Tag $sensor
    $tagType     = Escape-Tag $type

    # Line protocol: measurement,tagk=tagv field=value
    # Telegraf adds the timestamp itself when data_format=influx.
    Write-Output "lhm,hardware=$tagHardware,group=$tagGroup,sensor=$tagSensor,type=$tagType value=$numeric"
}

# --- main ----------------------------------------------------------------
try {
    $data = Invoke-RestMethod -Uri $Url -TimeoutSec $TimeoutSec
}
catch {
    # Write to stderr so Telegraf's exec input logs it, and exit non-zero
    # so the plugin reports a gather failure (visible via inputs.internal).
    [Console]::Error.WriteLine("lhm_to_lineprotocol: fetch failed -- $($_.Exception.Message)")
    exit 1
}

Walk-Sensors -Node $data
