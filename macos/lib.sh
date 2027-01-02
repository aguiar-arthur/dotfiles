DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
KEEP_BACKUPS=3

title() { printf '\n== %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
say() { printf '%-8s %s\n' "$1" "$2"; }

load_brew() {
  local candidate
  for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [ -x "$candidate" ] && eval "$("$candidate" shellenv)" && return
  done
}

trust_taps() {
  local kind name
  while read -r kind name; do
    brew trust "--$kind" "$name" >/dev/null || return 1
  done < <(sed -nE 's#^(brew|cask) "([^"/]+/[^"/]+/[^"/]+)".*#\1 \2#p' "$1" |
    sed 's/^brew /formula /' | sort -u)
}

step_brew() {
  title "Homebrew and programs"
  have brew || load_brew
  if ! have brew; then
    echo "Installing Homebrew (it asks for your password)"
    local installer
    installer="$(curl -fsSL --max-time 120 https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || {
      echo "ERROR  could not download the Homebrew installer (network?)"
      return 1
    }
    /bin/bash -c "$installer" || return 1
    load_brew
  fi
  trust_taps "$HERE/Brewfile" || return 1
  brew bundle --no-upgrade --file "$HERE/Brewfile"
}

step_link() {
  title "Links and app preferences"
  "$HERE/link.sh"
}

run_steps() {
  local step
  local -a failed=()
  for step in "$@"; do
    "step_$step" || failed+=("$step")
  done
  if [ "${#failed[@]}" -gt 0 ]; then
    printf '\nFailed: %s. Fix the errors above and run %s again.\n' "${failed[*]}" "${0#"$DOT/"}"
    return 1
  fi
  printf '\nDone: %s.\n' "$(basename "$HERE")"
}

prune_backups() {
  local dst="$1" old i
  local -a all=()
  while IFS= read -r old; do all+=("$old"); done < <(ls -1d "$dst".bak.* 2>/dev/null | sort)
  for ((i = 0; i < ${#all[@]} - KEEP_BACKUPS; i++)); do
    say prune "${all[$i]} (only the newest $KEEP_BACKUPS backups are kept)"
    rm -rf "${all[$i]}"
  done
}

link() {
  local src="$DOT/$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    say ok "$dst"
    return
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mv "$dst" "$dst.bak.$(date +%Y%m%d%H%M%S)"
    say backup "$dst"
    prune_backups "$dst"
  fi
  ln -s "$src" "$dst"
  say link "$dst -> $src"
}

claude_settings() {
  local wanted="$DOT/$1" settings="$2" result
  mkdir -p "$(dirname "$settings")"
  if result="$(
    python3 -I - "$wanted" "$settings" 2>/dev/null <<'PY'
import json, os, sys

wanted_path, path = sys.argv[1], sys.argv[2]


def merge(have, want):
    changed = False
    for key, value in want.items():
        if key not in have:
            have[key] = value
            changed = True
        elif isinstance(value, dict):
            changed |= merge(have[key], value)
        elif isinstance(value, list):
            added = [item for item in value if item not in have[key]]
            have[key].extend(added)
            changed |= bool(added)
    return changed


with open(wanted_path) as f:
    wanted = json.load(f)
data = {}
if os.path.exists(path):
    with open(path) as f:
        data = json.load(f)
changed = merge(data, wanted)
if changed:
    with open(path + ".tmp", "w") as f:
        json.dump(data, f, indent=2)
        f.write("\n")
    os.replace(path + ".tmp", path)
print("set" if changed else "ok")
PY
  )"; then
    say "$result" "$settings has the Claude Code settings"
  else
    say skip "$settings could not be read as JSON settings; it was left alone"
  fi
}

preference() {
  local key="$1" type="$2" value="$3" stored="$3"
  [ "$value" = false ] && stored=0
  if [ "$(defaults read -g "$key" 2>/dev/null)" = "$stored" ]; then
    say ok "$key $value"
    return
  fi
  defaults write -g "$key" "-$type" "$value"
  say set "$key $value (log out and in to apply)"
}

broken_startup_items() {
  python3 -I - "$@" <<'PY'
import glob, os, plistlib, sys

for folder in sys.argv[1:]:
    for path in sorted(glob.glob(os.path.join(folder, "*.plist"))):
        try:
            with open(path, "rb") as f:
                data = plistlib.load(f)
            program = data.get("Program") or (data.get("ProgramArguments") or [""])[0]
        except Exception:
            continue
        if not program.startswith("/"):
            continue
        try:
            os.stat(program)
        except FileNotFoundError:
            print(f"{path}\t{program}")
        except OSError:
            pass
PY
}

plain_git_login() {
  if git config --global --get-all credential.helper 2>/dev/null | grep -q '^store'; then
    say warn "git keeps logins in plain text (~/.git-credentials); drop credential.helper = store from ~/.gitconfig"
  fi
}
