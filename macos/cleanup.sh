#!/usr/bin/env bash
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib.sh"

UNUSED_DAYS=90
LEFTOVER_MIN_KB=1024
export HOMEBREW_NO_AUTO_UPDATE=1

confirm() {
  local answer
  [ -t 0 ] || return 1
  read -r -p "$1 [y/N] " answer || return 1
  [ "$answer" = y ] || [ "$answer" = Y ]
}

to_trash() {
  local dest
  dest="$HOME/.Trash/$(basename "$1")"
  [ ! -e "$dest" ] || dest="$dest $(date +%H%M%S)-$RANDOM"
  mv "$1" "$dest" && say trash "$1"
}

free_space() {
  df -k "$HOME" | awk 'NR==2 {printf "%.1f GB free", $4 / 1048576}'
}

finder() {
  perl -e 'alarm 300; exec @ARGV' osascript -e "tell application \"Finder\" to $1"
}

step_trash() {
  title "Trash"
  local count
  if ! count="$(finder "count items of trash" 2>/dev/null)"; then
    say skip "Finder did not answer: allow this terminal under Privacy & Security > Automation"
  elif [ "$count" = 0 ]; then
    say ok "empty"
  elif confirm "Empty the Trash ($count items)? This cannot be undone."; then
    finder "empty trash" && say ok "emptied"
  fi
}

step_caches() {
  title "Caches and logs (mole)"
  if ! have mo; then
    say skip "mole is not installed: run macos/apps/install.sh"
    return
  fi
  mo clean --dry-run
  echo "This includes the caches of games. To keep some: mo clean --whitelist"
  if confirm "Delete what is listed above?"; then
    mo clean
  fi
}

step_brew() {
  title "Homebrew leftovers"
  have brew || load_brew
  if ! have brew; then
    say skip "Homebrew not found"
    return
  fi
  local said
  said="$(brew autoremove --dry-run 2>/dev/null)"
  if [ -n "$said" ]; then
    echo "$said"
    if confirm "Remove the dependencies nothing needs?"; then
      brew autoremove
    fi
  else
    say ok "no dependency without a user"
  fi
  said="$(brew cleanup --prune=all --dry-run 2>/dev/null | tail -1)"
  if [ -n "$said" ]; then
    echo "$said"
    if confirm "Delete old versions and downloads?"; then
      brew cleanup --prune=all
    fi
  else
    say ok "no old version or download"
  fi
}

declared_programs() {
  cat "$HERE"/*/Brewfile | sed -nE 's/^(brew|cask) "([^"]+)".*/\2/p' | sed 's#.*/##; s/@.*//'
}

step_undeclared() {
  title "Programs in no Brewfile"
  have brew || return 0
  local declared kind name short item
  local -a extra=()
  declared="$(declared_programs)"
  for kind in formula cask; do
    while read -r name; do
      [ -n "$name" ] || continue
      short="${name##*/}"
      grep -qxF "${short%@*}" <<<"$declared" || extra+=("$kind $name")
    done <<<"$(if [ "$kind" = formula ]; then brew leaves --installed-on-request; else brew list --cask -1; fi)"
  done
  if [ "${#extra[@]}" -eq 0 ]; then
    say ok "every program comes from a Brewfile"
    return
  fi
  for item in "${extra[@]}"; do
    kind="${item%% *}"
    name="${item#* }"
    if confirm "Uninstall $name ($kind)?"; then
      brew uninstall "--$kind" "$name"
    else
      say keep "$name"
    fi
  done
}

step_startup() {
  title "Startup items whose program is gone"
  local list plist program
  list="$(broken_startup_items "$HOME/Library/LaunchAgents" /Library/LaunchAgents /Library/LaunchDaemons)"
  if [ -z "$list" ]; then
    say ok "none"
    return
  fi
  while IFS=$'\t' read -r plist program <&3; do
    say broken "${plist##*/} starts $program"
    case "$plist" in
    "$HOME"/*)
      if confirm "Move it to the Trash?"; then
        launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null
        to_trash "$plist"
      fi
      ;;
    *) say manual "sudo rm '$plist'" ;;
    esac
  done 3<<<"$list"
}

installed_ids() {
  python3 -I - /Applications "$HOME/Applications" /System/Applications \
    "/Library/Application Support" "$HOME/Library/Application Support" <<'PY'
import os, plistlib, subprocess, sys

roots = sys.argv[1:]
query = "kMDItemContentTypeTree == 'com.apple.application-bundle'"
try:
    roots += subprocess.run(["mdfind", query], capture_output=True, text=True, timeout=60).stdout.splitlines()
except (OSError, subprocess.TimeoutExpired):
    pass
for root in roots:
    for folder, _, files in os.walk(root):
        if "Info.plist" in files:
            try:
                with open(os.path.join(folder, "Info.plist"), "rb") as f:
                    print(plistlib.load(f)["CFBundleIdentifier"])
            except Exception:
                pass
try:
    jobs = subprocess.run(["launchctl", "list"], capture_output=True, text=True, timeout=30).stdout
    print("\n".join(line.split("\t")[-1] for line in jobs.splitlines()[1:]))
except (OSError, subprocess.TimeoutExpired):
    pass
PY
}

leftovers() {
  python3 -I - "$HOME/Library" "$LEFTOVER_MIN_KB" "$1" <<'PY'
import os, re, sys

library, least, ids = sys.argv[1], int(sys.argv[2]), sys.argv[3]
with open(ids) as f:
    installed = {line.strip().lower() for line in f if line.strip()}
if not installed:
    sys.exit(1)


def vendor(ident):
    return ".".join(ident.split(".")[:2])


def size(path):
    total = os.lstat(path).st_blocks
    for folder, dirs, files in os.walk(path):
        for name in dirs + files:
            try:
                total += os.lstat(os.path.join(folder, name)).st_blocks
            except OSError:
                pass
    return total // 2


vendors = {vendor(ident) for ident in installed} | {"com.apple"}
shape = re.compile(r"^(?!group\.)[a-z]{2,6}\.[a-z0-9_-]+\.[a-z0-9_.-]+$")
found = {}
for sub in ("Application Support", "Caches", "Preferences", "HTTPStorages",
            "Saved Application State", "WebKit", "Logs"):
    try:
        names = os.listdir(os.path.join(library, sub))
    except OSError:
        continue
    for name in names:
        ident = re.sub(r"\.(plist|savedstate|binarycookies)$", "", name.lower())
        if shape.match(ident) and vendor(ident) not in vendors:
            found.setdefault(ident, []).append(os.path.join(library, sub, name))
for ident, paths in sorted(found.items()):
    total = sum(size(path) for path in paths)
    if total >= least:
        print("\t".join([ident, str(total), *paths]))
PY
}

step_leftovers() {
  title "Data of apps that are no longer installed"
  local ids list line path
  local -a fields=()
  ids="$(mktemp)"
  installed_ids >"$ids"
  if ! list="$(leftovers "$ids")"; then
    say skip "could not tell which apps are installed"
  elif [ -z "$list" ]; then
    say ok "none above $((LEFTOVER_MIN_KB / 1024)) MB"
  else
    echo "Guessed from names: read the paths before saying yes."
    while read -r line <&3; do
      IFS=$'\t' read -r -a fields <<<"$line"
      printf '\n%s (%s MB)\n' "${fields[0]}" "$((fields[1] / 1024))"
      printf '  %s\n' "${fields[@]:2}"
      if confirm "Move to the Trash?"; then
        for path in "${fields[@]:2}"; do to_trash "$path"; done
      fi
    done 3<<<"$list"
  fi
  rm -f "$ids"
}

unused_apps() {
  local folder app used seen now
  now="$(date +%s)"
  for folder in /Applications "$HOME/Applications"; do
    for app in "$folder"/*.app; do
      [ -d "$app" ] && [ "${app##*/}" != Safari.app ] || continue
      used="$(mdls -raw -name kMDItemLastUsedDate "$app" 2>/dev/null)"
      if ! seen="$(date -j -f '%Y-%m-%d %H:%M:%S %z' "$used" +%s 2>/dev/null)"; then
        printf '  %-14s %s\n' "no record" "${app##*/}"
      elif [ $(((now - seen) / 86400)) -ge "$UNUSED_DAYS" ]; then
        printf '  %-14s %s\n' "$(((now - seen) / 86400)) days" "${app##*/}"
      fi
    done
  done
}

step_apps() {
  title "Apps not opened in $UNUSED_DAYS days"
  local list
  list="$(unused_apps)"
  if [ -z "$list" ]; then
    say ok "none"
    return
  fi
  echo "$list"
  if have mo && confirm "Open mole to uninstall apps with their data?"; then
    mo uninstall
  fi
}

step_installers() {
  have mo || return 0
  title "Installers and build folders"
  if confirm "Look for old installer files (mo installer)?"; then
    mo installer
  fi
  if confirm "Look for build folders in projects (mo purge)?"; then
    mo purge
  fi
}

step_big_folders() {
  title "Folders over 500 MB, to look at by hand"
  du -sk "$HOME/Library/Application Support"/* "$HOME/Library/Caches"/* "$HOME/.cache"/* 2>/dev/null |
    sort -rn | awk -F'\t' -v home="$HOME" '$1 > 512000 {
      sub(home, "~", $2)
      printf "  %6.1f GB  %s\n", $1 / 1048576, $2
    }'
}

main() {
  local before
  [ -t 0 ] || echo "No terminal: every question counts as no."
  before="$(free_space)"
  step_trash
  step_caches
  step_brew
  step_undeclared
  step_startup
  step_leftovers
  step_apps
  step_installers
  step_big_folders
  printf '\nBefore: %s. Now: %s.\n' "$before" "$(free_space)"
  echo "What went to the Trash stays there until you empty it."
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main
fi
