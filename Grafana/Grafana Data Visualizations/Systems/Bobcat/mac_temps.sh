#!/bin/bash
# =============================================================================
# mac_temps.sh -- emit Telegraf line protocol from Apple SMC sensors.
# =============================================================================
# Called by telegraf [[inputs.exec]] every collection interval. Reads
# temperatures, fan speeds, and battery stats via iStats
# (https://github.com/Chris911/iStats), parses the human-readable output,
# and emits one line-protocol record per sensor on stdout.
#
# Install iStats (one-time, via Homebrew Ruby because macOS Sequoia's
# CommandLineTools SDK no longer ships matching system-Ruby headers, so
# gem extensions fail to build against /usr/bin/ruby):
#   brew install ruby
#   echo 'export PATH="/usr/local/opt/ruby/bin:$(/usr/local/opt/ruby/bin/gem environment gemdir)/bin:$PATH"' >> ~/.zshrc
#   exec zsh
#   gem install iStats
#
# Optional -- expose every available SMC sensor. iStats default shows just
# CPU temp + fans + battery. To unlock the ~50-sensor "Extra Stats" section
# (per-core temps, GPU proximity, heatpipe, palm rest, AirPort, etc.):
#   istats scan          # probe every SMC key on this Mac
#   istats enable all    # turn them all on
#
# Run standalone to inspect what Telegraf will see:
#   /usr/local/etc/telegraf.d/helpers/mac_temps.sh
#
# Tags emitted:
#   group     -- "temperature", "fan", or "battery"
#   sensor    -- stable identifier:
#                  - "cpu" for the headline CPU temp
#                  - "battery" for the battery probe temp
#                  - 4-char SMC key (TC0D, TG0P, Th1H, ...) for extras
#                  - "fan0", "fan1", ... for fans
#                  - "cycles", "current_charge_mah", "max_charge_mah",
#                    "design_capacity_mah" for battery state
#
# Field:
#   value     -- numeric reading (deg C for temperature, RPM for fan,
#                integer for cycles, integer mAh for charge metrics)
#
# Failure modes (all silent so Telegraf's log stays clean):
#   - istats binary missing           -> exit 0, no output
#   - istats errors at runtime        -> stderr suppressed, no output
#   - sensor reads 0 (fan stopped is real; filtered only for temps)
#     or -127 (SMC "disconnected" sentinel) -> that line is skipped
# =============================================================================

set -uo pipefail

# Hard-code the Homebrew Ruby stable symlink. `which istats` on this box
# resolves to /usr/local/Cellar/ruby/4.0.5/bin/istats, but the symlink at
# /usr/local/opt/ruby/bin/istats survives future Ruby formula upgrades.
ISTATS=/usr/local/opt/ruby/bin/istats

# Silently exit if iStats isn't on this host -- avoid logging an error every
# 10 seconds for a missing optional dependency.
[ -x "$ISTATS" ] || exit 0


# -----------------------------------------------------------------------------
# Run iStats once and parse all sections from a single output buffer.
# Sample output on bobcat:
#
#   --- CPU Stats ---
#   CPU temp:               61.0.C      <sparkline>
#
#   --- Fan Stats ---
#   Total fans in system:   2
#   Fan 0 speed:            2175 RPM    <sparkline>
#   Fan 1 speed:            2012 RPM    <sparkline>
#
#   --- Battery Stats ---
#   Battery health:         unknown
#   Cycle count:            202         <sparkline>  20.2%
#   Max cycles:             1000
#   Current charge:         4490 mAh    <sparkline>  79%
#   Maximum charge:         5929 mAh    <sparkline>  80.8%
#   Design capacity:        7336 mAh
#   Battery temp:           34.89.C
#
#   --- Extra Stats ---
#   TaLC Unknown temp:      45.69.C     <sparkline>
#   Th1H NB/CPU/GPU HeatPipe 1 Proximity temp: 58.19.C  <sparkline>
#   TC0P CPU 0 Proximity temp:  61.0.C  <sparkline>
#   ...
#
# Degree symbol is multi-byte UTF-8; we extract the numeric portion via
# regex so unit encoding doesn't matter.
# -----------------------------------------------------------------------------
"$ISTATS" 2>/dev/null | awk '
    # ---- CPU temp ---------------------------------------------------------
    /^CPU temp:/ {
        if (match($0, /-?[0-9]+(\.[0-9]+)?/) == 0) next
        val = substr($0, RSTART, RLENGTH)
        if (val+0 == 0 || val+0 == -127) next
        print "mac_smc,group=temperature,sensor=cpu value=" val
        next
    }

    # ---- Fan speeds (Fan 0 speed, Fan 1 speed, ...) -----------------------
    # First numeric on the line is the actual speed; the sparkline trailing
    # the line has no digits, so first-match is safe.
    /^Fan [0-9]+ speed:/ {
        fan_num = $2
        if (match($0, /[0-9]+(\.[0-9]+)?/) == 0) next
        # That first match was actually the fan number in $2; skip past it
        # by re-matching starting after the colon.
        rest = $0
        sub(/^[^:]+:[[:space:]]*/, "", rest)
        if (match(rest, /[0-9]+(\.[0-9]+)?/) == 0) next
        val = substr(rest, RSTART, RLENGTH)
        # Fan 0 RPM is meaningful (stopped) -- keep it.
        print "mac_smc,group=fan,sensor=fan" fan_num " value=" val
        next
    }

    # ---- Battery temp (lives in Battery Stats, not Extra Stats) -----------
    /^Battery temp:/ {
        if (match($0, /-?[0-9]+(\.[0-9]+)?/) == 0) next
        val = substr($0, RSTART, RLENGTH)
        if (val+0 == 0 || val+0 == -127) next
        print "mac_smc,group=temperature,sensor=battery value=" val
        next
    }

    # ---- Battery cycle count ----------------------------------------------
    /^Cycle count:/ {
        # Skip past colon to avoid matching anything in the label.
        rest = $0
        sub(/^[^:]+:[[:space:]]*/, "", rest)
        if (match(rest, /[0-9]+/) == 0) next
        val = substr(rest, RSTART, RLENGTH)
        print "mac_smc,group=battery,sensor=cycles value=" val
        next
    }

    # ---- Battery charge / capacity (mAh) ----------------------------------
    /^Current charge:/ {
        rest = $0
        sub(/^[^:]+:[[:space:]]*/, "", rest)
        if (match(rest, /[0-9]+/) == 0) next
        val = substr(rest, RSTART, RLENGTH)
        print "mac_smc,group=battery,sensor=current_charge_mah value=" val
        next
    }
    /^Maximum charge:/ {
        rest = $0
        sub(/^[^:]+:[[:space:]]*/, "", rest)
        if (match(rest, /[0-9]+/) == 0) next
        val = substr(rest, RSTART, RLENGTH)
        print "mac_smc,group=battery,sensor=max_charge_mah value=" val
        next
    }
    /^Design capacity:/ {
        rest = $0
        sub(/^[^:]+:[[:space:]]*/, "", rest)
        if (match(rest, /[0-9]+/) == 0) next
        val = substr(rest, RSTART, RLENGTH)
        print "mac_smc,group=battery,sensor=design_capacity_mah value=" val
        next
    }

    # ---- Extra SMC temperature sensors ------------------------------------
    # Lines look like:
    #   "TC0P CPU 0 Proximity temp:    61.0.C     <sparkline>"
    #   "TaLC Unknown temp:            45.69.C    <sparkline>"
    # Match: exactly 4 alphanumeric chars at line start, then a space,
    # then any descriptive text, then " temp:", then the value.
    /^[A-Za-z][A-Za-z0-9]{3} .* temp:/ {
        code = $1
        # Locate the " temp:" boundary and pull the numeric after it.
        n = index($0, " temp:")
        if (n == 0) next
        rest = substr($0, n + 6)
        if (match(rest, /-?[0-9]+(\.[0-9]+)?/) == 0) next
        val = substr(rest, RSTART, RLENGTH)
        # SMC "sensor disconnected" sentinel -- skip.
        if (val+0 == -127) next
        # Some sensors read literal 0 when offline; keep them but tag-only
        # filter the obviously-dead ones.
        if (val+0 == 0) next
        print "mac_smc,group=temperature,sensor=" code " value=" val
    }
'
