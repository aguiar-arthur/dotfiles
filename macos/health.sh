#!/usr/bin/env bash
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib.sh"

FIREWALL=/usr/libexec/ApplicationFirewall/socketfilterfw
STARTUP_DIRS=("$HOME/Library/LaunchAgents" /Library/LaunchAgents /Library/LaunchDaemons)
FINDINGS=()

report() {
  printf '%-5s %-30s %s\n' "$1" "$2" "$3"
  case "$1" in
  WARN | FAIL) FINDINGS+=("$1  $2: $3") ;;
  esac
}

limit() {
  local seconds="$1"
  shift
  perl -e 'alarm shift; exec @ARGV' "$seconds" "$@"
}

check_system() {
  title "System"
  local booted days said count
  report INFO "macOS" "$(sw_vers -productVersion)"
  booted="$(sysctl -n kern.boottime | sed -E 's/.*\{ sec = ([0-9]+).*/\1/')"
  days=$((($(date +%s) - booted) / 86400))
  if [ "$days" -gt 14 ]; then
    report WARN "Uptime" "$days days without a restart"
  else
    report OK "Uptime" "$days days"
  fi
  echo "      looking for updates (up to 90 s)"
  if ! said="$(limit 90 softwareupdate -l 2>&1)"; then
    report SKIP "Software updates" "could not ask (network?)"
  elif grep -q 'No new software available' <<<"$said"; then
    report OK "Software updates" "none pending"
  else
    count="$(grep -c '\* Label:' <<<"$said")"
    report WARN "Software updates" "$count pending: System Settings > General > Software Update"
  fi
}

check_memory() {
  title "Memory"
  local level free swap
  level="$(sysctl -n kern.memorystatus_vm_pressure_level)"
  free="$(memory_pressure -Q | sed -n 's/.*free percentage: //p')"
  case "$level" in
  1) report OK "Memory pressure" "normal, $free free" ;;
  2) report WARN "Memory pressure" "high, $free free" ;;
  *) report FAIL "Memory pressure" "critical, $free free" ;;
  esac
  swap="$(sysctl -n vm.swapusage | sed -E 's/.*used = ([0-9]+).*/\1/')"
  if [ "$swap" -gt 4096 ]; then
    report WARN "Swap" "$swap MB in use"
  else
    report OK "Swap" "$swap MB in use"
  fi
  ps -axo rss=,comm= | sort -rn | head -5 | awk '{
    kb = $1
    $1 = ""
    n = split($0, path, "/")
    printf "      %6d MB  %s\n", kb / 1024, path[n]
  }'
}

check_disk() {
  title "Disk and battery"
  local volume=/System/Volumes/Data free gb smart power condition capacity
  [ -d "$volume" ] || volume=/
  read -r gb free <<<"$(df -k "$volume" | awk 'NR==2 {printf "%d %d", $4 / 1048576, $4 * 100 / $2}')"
  if [ "$free" -lt 5 ]; then
    report FAIL "Free space" "$gb GB ($free%)"
  elif [ "$free" -lt 15 ]; then
    report WARN "Free space" "$gb GB ($free%)"
  else
    report OK "Free space" "$gb GB ($free%)"
  fi
  smart="$(diskutil info disk0 | sed -n 's/.*SMART Status: *//p')"
  case "$smart" in
  Verified) report OK "Disk health (SMART)" "$smart" ;;
  "") report SKIP "Disk health (SMART)" "not reported" ;;
  *) report FAIL "Disk health (SMART)" "$smart: back up now" ;;
  esac
  if tmutil destinationinfo 2>&1 | grep -q 'No destinations'; then
    report WARN "Time Machine" "no backup destination"
  else
    report OK "Time Machine" "a destination is set"
  fi
  power="$(system_profiler SPPowerDataType 2>/dev/null)"
  condition="$(sed -n 's/.*Condition: *//p' <<<"$power")"
  capacity="$(sed -n 's/.*Maximum Capacity: *\([0-9]*\)%.*/\1/p' <<<"$power")"
  if [ -z "$condition" ]; then
    report SKIP "Battery" "none found"
  elif [ "$condition" != Normal ] || [ "${capacity:-100}" -lt 80 ]; then
    report WARN "Battery" "$condition, ${capacity:-?}% of its capacity"
  else
    report OK "Battery" "$condition, ${capacity:-?}% of its capacity"
  fi
}

protection() {
  local name="$1" wanted="$2" said="$3"
  if grep -q "$wanted" <<<"$said"; then
    report OK "$name" "on"
  else
    report FAIL "$name" "off"
  fi
}

check_security() {
  title "Security"
  local key service port lock admins panics
  protection "System Integrity Protection" "status: enabled" "$(csrutil status 2>&1)"
  protection "Gatekeeper" "assessments enabled" "$(spctl --status 2>&1)"
  protection "FileVault" "FileVault is On" "$(fdesetup status 2>&1)"
  protection "Firewall" "is enabled" "$("$FIREWALL" --getglobalstate 2>&1)"
  for key in CriticalUpdateInstall AutomaticallyInstallMacOSUpdates; do
    if [ "$(defaults read /Library/Preferences/com.apple.SoftwareUpdate "$key" 2>/dev/null)" = 0 ]; then
      report WARN "Automatic updates" "$key is off"
    fi
  done
  for service in "Remote login:22" "File sharing:445" "Screen sharing:5900"; do
    port="${service##*:}"
    if nc -z -G 1 127.0.0.1 "$port" >/dev/null 2>&1; then
      report WARN "${service%:*}" "accepting connections on port $port"
    else
      report OK "${service%:*}" "off"
    fi
  done
  lock="$(sysadminctl -screenLock status 2>&1 | sed -n 's/.*screenLock //p')"
  case "$lock" in
  *off*) report WARN "Screen lock" "no password after sleep" ;;
  "") report SKIP "Screen lock" "not reported" ;;
  *) report INFO "Screen lock" "$lock" ;;
  esac
  if [ "$(defaults read /Library/Preferences/com.apple.loginwindow GuestEnabled 2>/dev/null)" = 1 ]; then
    report WARN "Guest account" "on"
  fi
  admins="$(dscl . -read /Groups/admin GroupMembership 2>/dev/null | tr ' ' '\n' |
    grep -vE '^(GroupMembership:|root|_.*)$' | tr '\n' ' ')"
  report INFO "Administrators" "$admins"
  panics="$(find /Library/Logs/DiagnosticReports -name '*.panic' -mtime -30 2>/dev/null | wc -l | tr -d ' ')"
  if [ "$panics" -gt 0 ]; then
    report WARN "Kernel panics" "$panics in the last 30 days (/Library/Logs/DiagnosticReports)"
  else
    report OK "Kernel panics" "none in the last 30 days"
  fi
}

check_startup() {
  title "Starts on its own"
  local plist broken=0 folder
  while IFS=$'\t' read -r plist _; do
    [ -n "$plist" ] || continue
    broken=$((broken + 1))
    report WARN "Startup item" "${plist##*/} points to a program that is gone"
  done <<<"$(broken_startup_items "${STARTUP_DIRS[@]}")"
  [ "$broken" -gt 0 ] || report OK "Startup items" "every program they start exists"
  for folder in "${STARTUP_DIRS[@]}"; do
    for plist in "$folder"/*.plist; do
      [ -e "$plist" ] && printf '      %s\n' "${plist##*/}"
    done
  done
}

summary() {
  title "Summary"
  if [ "${#FINDINGS[@]}" -eq 0 ]; then
    echo "Nothing needs attention."
    return
  fi
  printf '%s\n' "${FINDINGS[@]}"
  printf '\nmacos/cleanup.sh deals with disk space, leftovers and broken startup items.\n'
}

main() {
  check_system
  check_memory
  check_disk
  check_security
  check_startup
  summary
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main
fi
