have() { command -v "$1" >/dev/null 2>&1; }
pass() {
  printf 'pass   %s\n' "$1"
  PASSED=$((PASSED + 1))
}
fail() {
  printf 'FAIL   %s\n' "$1"
  [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/         /'
  FAILED=$((FAILED + 1))
}
skip() {
  printf 'skip   %s (%s)\n' "$1" "$2"
  SKIPPED=$((SKIPPED + 1))
}

lock_hash() { shasum "$DOT/config/nvim/lazy-lock.json" | cut -d' ' -f1; }

check() {
  local name="$1" out
  shift
  if out="$("$@" 2>&1)"; then
    pass "$name"
  else
    fail "$name" "$out"
  fi
}

check_silent() {
  local name="$1" out
  shift
  out="$("$@" 2>&1)"
  if [ -z "$out" ]; then
    pass "$name"
  else
    fail "$name" "$out"
  fi
}

lua_check() {
  local name="$1" out tag what why
  if out="$(env DOT="$DOT" perl -e 'alarm 120; exec @ARGV' nvim --headless -n -i NONE \
    -c "lua local ok, e = pcall(dofile, '$DOT/tests/$2') if not ok then io.stderr:write(tostring(e)) vim.cmd('cquit 1') end" 2>&1)"; then
    pass "$name"
    while IFS=$'\t' read -r tag what why; do
      [ "$tag" = SKIP ] && skip "$what" "$why"
    done <<<"$out"
  else
    fail "$name" "$out"
  fi
}

tool() {
  local name="$1" tool="$2"
  shift 2
  if have "$tool"; then
    check "$name" "$@"
  else
    skip "$name" "$tool not installed"
  fi
}
