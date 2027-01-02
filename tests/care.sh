# shellcheck shell=bash

care_home() {
  local dir="$QUICK_STATE/care-$1" item
  rm -rf "$dir"
  mkdir -p "$dir/.Trash" "$dir/Library/LaunchAgents"
  for item in "Caches/com.gone.app" "Application Support/com.kept.app" "Application Support/com.kept.helper" \
    "Caches/com.apple.thing" "Application Support/Named Folder"; do
    mkdir -p "$dir/Library/$item"
    echo x >"$dir/Library/$item/file"
  done
  printf '<plist version="1.0"><dict><key>Program</key><string>%s</string></dict></plist>\n' "$dir/gone" >"$dir/Library/LaunchAgents/gone.plist"
  printf '<plist version="1.0"><dict><key>Program</key><string>/bin/ls</string></dict></plist>\n' >"$dir/Library/LaunchAgents/kept.plist"
  echo "$dir"
}

care_run() {
  local dir="$1" answer="$2"
  shift 2
  (
    export HOME="$dir"
    . "$DOT/macos/cleanup.sh"
    LEFTOVER_MIN_KB=0
    installed_ids() { echo com.kept.app; }
    launchctl() { :; }
    mdls() { echo '(null)'; }
    mo() { echo "mo $*" >>"$dir/calls"; }
    finder() {
      echo "finder $*" >>"$dir/calls"
      echo 3
    }
    brew() {
      echo "brew $*" >>"$dir/calls"
      case "$*" in
      "leaves --installed-on-request") printf '%s\n' git python@3.15 stray some/tap/starship ;;
      *"--dry-run") echo "would remove something" ;;
      esac
    }
    [ "$answer" = ask ] || confirm() { echo "asked $1" >>"$dir/calls"; }
    "$@"
  )
}

care_asks_first() {
  local dir changed
  dir="$(care_home ask)"
  care_run "$dir" ask main </dev/null >/dev/null 2>&1 || {
    echo "cleanup.sh failed without a terminal"
    return 1
  }
  grep -q '^finder count items of trash$' "$dir/calls" || {
    echo "the fake Finder was not asked: the real one was"
    return 1
  }
  changed="$(grep -E 'empty trash|^mo (clean$|uninstall|installer|purge)|^brew (uninstall|autoremove$|cleanup --prune=all$)' "$dir/calls")"
  [ -z "$changed" ] && [ -d "$dir/Library/Caches/com.gone.app" ] && [ -f "$dir/Library/LaunchAgents/gone.plist" ] || {
    echo "changed something without a yes: $changed"
    return 1
  }
}

care_leftovers() {
  local dir left
  dir="$(care_home leftovers)"
  care_run "$dir" yes step_leftovers >/dev/null 2>&1
  care_run "$dir" yes step_startup >/dev/null 2>&1
  left="$(cd "$dir/Library" && ls -d "Caches/com.gone.app" "Application Support/com.kept.app" "Application Support/com.kept.helper" \
    "Caches/com.apple.thing" "Application Support/Named Folder" LaunchAgents/*.plist 2>/dev/null | LC_ALL=C sort | tr '\n' ',')"
  [ "$left" = "Application Support/Named Folder,Application Support/com.kept.app,Application Support/com.kept.helper,Caches/com.apple.thing,LaunchAgents/kept.plist," ] &&
    [ -d "$dir/.Trash/com.gone.app" ] && [ -f "$dir/.Trash/gone.plist" ] || {
      echo "wanted only the gone app's data and startup item in the Trash, left: $left"
      return 1
    }
}

care_undeclared() {
  local dir asked
  dir="$(care_home undeclared)"
  care_run "$dir" yes step_undeclared >/dev/null 2>&1
  asked="$(grep '^asked' "$dir/calls")"
  [ "$asked" = "asked Uninstall stray (formula)?" ] || {
    echo "wanted only the program in no Brewfile offered, got: $asked"
    return 1
  }
}

care_protections() {
  local said
  said="$(
    . "$DOT/macos/health.sh"
    csrutil() { echo "System Integrity Protection status: disabled."; }
    spctl() { echo "assessments enabled"; }
    fdesetup() { echo "FileVault is On."; }
    FIREWALL="echo"
    defaults() { :; }
    nc() { return 1; }
    sysadminctl() { echo "screenLock is off" >&2; }
    dscl() { echo "GroupMembership: root someone"; }
    find() { :; }
    check_security
    summary
  )"
  for wanted in "FAIL  System Integrity Protection: off" "FAIL  Firewall: off" "WARN  Screen lock"; do
    grep -q "^$wanted" <<<"$said" || {
      printf 'missing "%s" in:\n%s\n' "$wanted" "$said"
      return 1
    }
  done
  if grep -qE '^(WARN|FAIL) +(Gatekeeper|FileVault|Remote login)' <<<"$said"; then
    printf 'flagged a protection that is on:\n%s\n' "$said"
    return 1
  fi
}
