#!/usr/bin/env bash
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib.sh"

CLOJURE="$DOT/config/nvim/lua/dotfiles/clojure/repl.lua"
SECURITY="$DOT/.github/workflows/security.yml"

clojars() {
  curl -fsS --max-time 30 "https://clojars.org/api/artifacts/$1" |
    perl -MJSON::PP -0e 'print((grep { /^[\d.]+$/ } map { $_->{version} } @{ decode_json(<STDIN>)->{recent_versions} })[0] // "")'
}

pypi() {
  curl -fsS --max-time 30 "https://pypi.org/pypi/$1/json" |
    perl -MJSON::PP -0e 'print decode_json(<STDIN>)->{info}{version} // ""'
}

bump() {
  local file="$1" pattern="$2" version="$3" name="$4"
  [ -n "$version" ] || {
    echo "ERROR  no version of $name found (network?)"
    return 1
  }
  V="$version" perl -pi -e "s/$pattern/\${1}\$ENV{V}\${2}/" "$file"
  say ok "$name $version"
}

step_brew() {
  title "Homebrew programs"
  have brew || load_brew
  brew update && brew upgrade
}

step_plugins() {
  title "Plugins (lazy-lock.json)"
  perl -e 'alarm 900; exec @ARGV' nvim --headless "+Lazy! update" +qa
}

step_nvim() {
  title "Mason packages and treesitter parsers"
  perl -e 'alarm 2400; exec @ARGV' nvim --headless "+lua require('dotfiles.install').run(true)" "+cquit 1"
}

step_versions() {
  title "nREPL, CIDER and zizmor versions"
  local failed=0
  bump "$CLOJURE" '(nrepl = ")[^"]+(")' "$(clojars nrepl/nrepl)" nrepl || failed=1
  bump "$CLOJURE" '(cider_nrepl = ")[^"]+(")' "$(clojars cider/cider-nrepl)" cider-nrepl || failed=1
  bump "$SECURITY" '(zizmor==)[\d.]+( )' "$(pypi zizmor)" zizmor || failed=1
  return "$failed"
}

step_tmux() {
  title "whichkey-tmux"
  "$DOT/macos/tmux/whichkey.sh"
}

step_tests() {
  title "Tests"
  "$DOT/tests/nvim.sh" full
}

main() {
  local step
  local -a failed=()
  for step in brew plugins nvim versions tmux tests; do
    "step_$step" || failed+=("$step")
  done
  title "What changed"
  git -C "$DOT" --no-optional-locks diff --stat
  if [ "${#failed[@]}" -gt 0 ]; then
    printf '\nFailed: %s. Fix the errors above and run macos/update.sh again.\n' "${failed[*]}"
    return 1
  fi
  printf '\nUpdated. Read the diff, then commit it.\n'
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main
fi
