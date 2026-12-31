#!/usr/bin/env bash
set -uo pipefail

unset VIRTUAL_ENV
DOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REAL_STATE="${XDG_STATE_HOME:-$HOME/.local/state}"
QUICK_STATE="$(mktemp -d)"
trap 'rm -rf "$QUICK_STATE"' EXIT
MODE="${1:-quick}"
PASSED=0
FAILED=0
SKIPPED=0

case "$MODE" in
quick | full | fresh) ;;
*)
  echo "usage: tests/nvim.sh [quick|full|fresh]" >&2
  exit 2
  ;;
esac

for part in lib core workspace code markdown org tex tmux; do
  . "$DOT/tests/$part.sh"
done

mason_python() {
  local broken
  broken="$(nvim --headless -c "lua local m = require('dotfiles.install.mason') local b = m.broken() io.write(table.concat(vim.tbl_filter(function(n) return b[n] end, m.wanted(require('config.settings'))), ' '))" +qa 2>&1)"
  if [ -z "$broken" ]; then
    pass "Mason's Python tools still have their Python"
  else
    fail "Mason's Python tools still have their Python" "run macos/nvim/install.sh to reinstall: $broken"
  fi
}

lua_types() {
  local lls="$1" rc="$QUICK_STATE/luarc.json" runtime said
  runtime="$(nvim --headless --clean -c 'lua io.write(vim.env.VIMRUNTIME)' +qa 2>&1)"
  printf '%s\n' "{" \
    '"runtime.version": "LuaJIT",' \
    "\"workspace.library\": [\"$runtime/lua\", \"$HOME/.local/share/nvim/lazy/snacks.nvim/lua\"]," \
    '"workspace.checkThirdParty": false,' \
    '"diagnostics.globals": ["Snacks"],' \
    '"diagnostics.disable": ["missing-fields", "param-type-mismatch", "cast-local-type", "need-check-nil"]' \
    "}" >"$rc"
  said="$(perl -e 'alarm 120; exec @ARGV' "$lls" --check "$DOT/config/nvim" --configpath "$rc" \
    --checklevel=Warning --logpath "$QUICK_STATE/lls" 2>&1 | tr '\r' '\n')"
  case "$said" in
  *"no problems found"*) ;;
  *)
    printf '%s\n' "$said" | grep -v '^ *>' | grep -v '^ *$'
    return 1
    ;;
  esac
}

fake_registry() {
  case "$*" in
  *nrepl/nrepl*) echo '{"recent_versions":[{"version":"1.9.0-alpha1"},{"version":"1.8.0"}]}' ;;
  *clojars*) echo '{"recent_versions":[{"version":"0.65.1"}]}' ;;
  *pypi*) echo '{"info":{"version":"1.40.0"}}' ;;
  esac
}

update_versions() {
  local dir="$QUICK_STATE/update" said
  mkdir -p "$dir"
  printf 'local versions = { nrepl = "1.0.0", cider_nrepl = "0.1.0" }\n' >"$dir/clojure.lua"
  printf '        run: pipx run zizmor==1.0.0 .github/workflows\n' >"$dir/security.yml"
  said="$(
    . "$DOT/macos/update.sh"
    CLOJURE="$dir/clojure.lua" SECURITY="$dir/security.yml"
    curl() { fake_registry "$@"; }
    step_versions
  )" || {
    echo "$said"
    return 1
  }
  grep -q 'nrepl = "1.8.0", cider_nrepl = "0.65.1"' "$dir/clojure.lua" || {
    echo "skipped a pre-release or missed a version: $(cat "$dir/clojure.lua")"
    return 1
  }
  grep -q 'zizmor==1.40.0 ' "$dir/security.yml" || {
    echo "zizmor not bumped: $(cat "$dir/security.yml")"
    return 1
  }
}

diff_session() {
  local a="$QUICK_STATE/diff/a" b="$QUICK_STATE/diff/b" said
  mkdir -p "$a" "$b"
  echo a >"$a/f.txt"
  echo b >"$b/f.txt"
  said="$(nvim --headless -d "$a" "$b" -c 'lua vim.defer_fn(function() io.write(#vim.tbl_filter(function(w) return vim.wo[w].diff end, vim.api.nvim_list_wins()), " ", tostring(package.loaded.persistence == nil)) vim.cmd("qa!") end, 1000)' 2>&1)"
  [ "$said" = "2 true" ] || {
    echo "wanted the two files side by side and no session, got: $said"
    return 1
  }
}

clock_frame() {
  local frame
  frame="$(bash "$DOT/config/nvim/dashboard/clock.sh" 1)" || return 1
  case "$frame" in *█*) ;; *) echo "no digits in the frame" && return 1 ;; esac
  case "$frame" in *"$(LC_ALL=C date +%Y)"*) ;; *) echo "no date under the digits" && return 1 ;; esac
  [ "$(printf '%s' "$frame" | wc -l)" -eq 10 ] || { echo "a frame must not end in a newline: the screen would scroll" && return 1; }
}

zsh_eza() {
  local rc="$DOT/config/zsh/dotfiles.zsh"
  zsh -f -i -c "source '$rc'; [[ \$aliases[ls] == eza* ]] && eval 'll \"$DOT/macos\"' && eval 'lt \"$DOT/macos\"'" >/dev/null || {
    echo "ls, ll or lt does not run eza in an interactive shell"
    return 1
  }
  zsh -f -c "source '$rc'; (( ! \$+aliases[ls] ))" || {
    echo "a script that sources dotfiles.zsh gets the eza alias"
    return 1
  }
}

zsh_present() {
  local said
  said="$(zsh -f -c "source '$DOT/config/zsh/dotfiles.zsh'; open() { print -r -- \"\$*\"; }; present --fullscreen=true")" || return 1
  [ "$said" = "-na Ghostty --args --config-file=$HOME/.config/ghostty/presentation.ghostty --fullscreen=true" ] || {
    echo "present opens a new Ghostty with the profile and the flags it is given, not: $said"
    return 1
  }
}

zsh_fzf() {
  local rc="$DOT/config/zsh/dotfiles.zsh"
  zsh -f -i -c "source '$rc'; [[ \$(bindkey '^R') == *fzf-history-widget && \$(bindkey '^T') == *fzf-file-widget && \$(bindkey '\ec') == *fzf-cd-widget && \$FZF_DEFAULT_OPTS == *282a36* ]]" || {
    echo "Ctrl-r, Ctrl-t or Alt-c does not run fzf in Dracula in an interactive shell"
    return 1
  }
  zsh -f -c "source '$rc'; [[ \$(bindkey '^R') != *fzf* ]]" || {
    echo "a script that sources dotfiles.zsh gets the fzf keys"
    return 1
  }
}

zsh_typing() {
  local rc="$DOT/config/zsh/dotfiles.zsh" prefix dir
  prefix="$(brew --prefix)"
  dir="$(mktemp -d)"
  for name in zsh-autosuggestions zsh-syntax-highlighting; do
    [ -r "$prefix/share/$name/$name.zsh" ] || {
      echo "$name is not installed: run macos/terminal/install.sh"
      return 1
    }
  done
  _ZO_DATA_DIR="$dir" zsh -f -i -c "source '$rc'; (( \$+functions[_zsh_autosuggest_start] && \$+functions[_zsh_highlight] && \$+functions[z] ))" </dev/null 2>/dev/null || {
    echo "suggestions, colors or z are missing in an interactive shell"
    return 1
  }
  _ZO_DATA_DIR="$dir" zsh -f -c "source '$rc'; (( ! \$+functions[_zsh_autosuggest_start] && ! \$+functions[_zsh_highlight] && ! \$+functions[z] ))" || {
    echo "a script that sources dotfiles.zsh gets the typing helpers"
    return 1
  }
}

git_delta() {
  local said
  said="$(printf 'one\n' | git diff --no-index --no-color - "$DOT/config/git/ignore" |
    delta --config "$DOT/config/git/config" --side-by-side --true-color=always --paging=never --width 80 2>&1)"
  [[ "$said" == *one*DS_Store* && "$said" == *"48;2;43;78;48"* ]] || {
    echo "delta does not show the two sides with our colors: $said"
    return 1
  }
}

mac_preferences() {
  local dir out="" said
  dir="$(mktemp -d)"
  said="$(
    . "$DOT/macos/lib.sh"
    defaults() {
      case "$1" in
      (read) cat "$dir/$3" 2>/dev/null ;;
      (write) [ "$5" = false ] && echo 0 >"$dir/$3" || echo "$5" >"$dir/$3" ;;
      esac
    }
    preference KeyRepeat int 2
    preference ApplePressAndHoldEnabled bool false
    preference KeyRepeat int 2
    preference ApplePressAndHoldEnabled bool false
    printf '[credential]\n\thelper = store\n' >"$dir/store"
    printf '[credential]\n\thelper = osxkeychain\n' >"$dir/keychain"
    GIT_CONFIG_GLOBAL="$dir/store" plain_git_login
    GIT_CONFIG_GLOBAL="$dir/keychain" plain_git_login
  )"
  [ "$(cut -d' ' -f1 <<<"$said" | tr '\n' ' ')" = "set set ok ok warn " ] || out="$out
wanted each preference set once and only the plain-text login warned about, got: $said"
  rm -rf "$dir"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}

zsh_completion() {
  local rc="$DOT/config/zsh/dotfiles.zsh" dir out=""
  dir="$(mktemp -d)"
  ZDOTDIR="$dir" zsh -f -i -c "source '$rc'; (( \$+_comps[git] ))" </dev/null >/dev/null 2>&1 || out="$out
an interactive shell has no git completion"
  ZDOTDIR="$dir" zsh -f -c "source '$rc'; (( ! \$+functions[compinit] ))" || out="$out
a script that sources dotfiles.zsh runs compinit"
  rm -rf "$dir"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}

zsh_prompt_gap() {
  local rc="$DOT/config/zsh/dotfiles.zsh" got wanted prompt
  prompt="$(STARSHIP_CONFIG="$DOT/config/starship/starship.toml" starship prompt)"
  case "$prompt" in
  $'\n'*) echo "Starship still starts the prompt with a blank line" && return 1 ;;
  esac
  got="$(TERM=xterm zsh -f -c "source '$rc'; source '$rc'; prompt_gap; print first; prompt_gap; print second; clear >/dev/null; prompt_gap; print third; print -l \$precmd_functions")"
  wanted=$'first\n\nsecond\nthird\nprompt_starship_precmd\nprompt_gap'
  [ "$got" = "$wanted" ] || {
    printf 'wanted:\n%s\ngot:\n%s\n' "$wanted" "$got"
    return 1
  }
}

link_backup() {
  local dir out=""
  dir="$(mktemp -d)"
  echo old >"$dir/plain"
  (
    . "$DOT/macos/lib.sh"
    link config/git/ignore "$dir/plain"
  ) >/dev/null
  [ -L "$dir/plain" ] || out="$out
a file in the way was not replaced by the link"
  compgen -G "$dir/plain.bak.*" >/dev/null || out="$out
a backup does not sit beside its file"
  rm -rf "$dir"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}

ghostty_config() {
  local app=/Applications/Ghostty.app/Contents/MacOS/ghostty
  if [ -x "$app" ]; then
    check "ghostty: the config is valid" "$app" +validate-config --config-file="$DOT/config/ghostty/config.ghostty"
    check "ghostty: the presentation profile is valid on top of it" "$app" +validate-config --config-file="$DOT/config/ghostty/config.ghostty" --config-file="$DOT/config/ghostty/presentation.ghostty"
  else
    skip "ghostty: the config is valid" "Ghostty not installed"
  fi
}

claude_settings_merge() {
  local dir out=""
  dir="$(mktemp -d)"
  printf '{"model":"opus","preferredNotifChannel":"iterm2","permissions":{"deny":["Read(mine)"]},"hooks":{"Stop":[]}}' >"$dir/settings.json"
  echo "{broken" >"$dir/broken.json"
  (
    . "$DOT/macos/lib.sh"
    claude_settings config/claude/settings.json "$dir/settings.json"
    claude_settings config/claude/settings.json "$dir/settings.json"
    claude_settings config/claude/settings.json "$dir/new/settings.json"
    claude_settings config/claude/settings.json "$dir/broken.json"
  ) >/dev/null
  python3 -I - "$DOT/config/claude/settings.json" "$dir/settings.json" >/dev/null 2>&1 <<'PY' || out="$out
the settings lost a choice of theirs, missed one of ours or got one twice"
import json, sys

want, got = (json.load(open(path)) for path in sys.argv[1:])
assert got["model"] == "opus" and got["preferredNotifChannel"] == "iterm2"
assert got["permissions"]["deny"] == ["Read(mine)"] + want["permissions"]["deny"]
assert got["hooks"] == {"Stop": [], **want["hooks"]}
assert got["statusLine"] == want["statusLine"]
PY
  [ -f "$dir/new/settings.json" ] || out="$out
missing settings were not created"
  [ "$(cat "$dir/broken.json")" = "{broken" ] || out="$out
settings that are not JSON were rewritten"
  rm -rf "$dir"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}

claude_statusline() {
  local dir tree full bare colored out=""
  dir="$(cd "$(mktemp -d)" && pwd -P)"
  tree="$dir/app/.claude/worktrees/fix"
  git init -q -b main "$dir/app"
  git -C "$dir/app" -c user.name=t -c user.email=t -c commit.gpgsign=false commit -q --allow-empty -m one
  git -C "$dir/app" worktree add -q -b worktree-fix "$tree"
  mkdir -p "$tree/new" "$dir/plain"
  touch "$tree/new/one" "$tree/new/two"
  status_of() {
    printf '{"workspace":{"current_dir":"%s"},"model":{"display_name":"M"}%s}' "$1" "$2" |
      GIT_CEILING_DIRECTORIES="$dir" "$DOT/config/claude/statusline.sh"
  }
  plain_text() { sed $'s/\033\\[[0-9;]*m//g'; }
  colored="$(status_of "$tree" ',"session_name":"Fix the login","effort":{"level":"high"},"context_window":{"used_percentage":34.6},"rate_limits":{"five_hour":{"used_percentage":65},"seven_day":{"used_percentage":85.2}},"cost":{"total_lines_added":120,"total_lines_removed":30},"pr":{"number":12,"review_state":"changes_requested"}')"
  full="$(plain_text <<<"$colored")"
  bare="$(status_of "$dir/plain" '' | plain_text)"
  [ "$full" = $'app (worktree-fix ●2) · PR #12 changes requested · Fix the login\nM high · context 34% · 5h 65% · 7d 85% · +120 -30' ] || out="$out
with everything to show: $full"
  [ "$bare" = $'plain\nM · context 0%' ] || out="$out
with nothing but the folder and the model: $bare"
  [[ $colored == *$'\033[32mcontext 34%'* && $colored == *$'\033[33m5h 65%'* && $colored == *$'\033[31m7d 85%'* ]] || out="$out
the gauges are not green, yellow and red by how full they are"
  rm -rf "$dir"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}

notify_script() {
  local dir out="" said
  dir="$(cd "$(mktemp -d)" && pwd -P)"
  mkdir "$dir/site"
  printf '#!/bin/sh\nprintf "%%s|" "$@" >"%s/args"\n' "$dir" >"$dir/osascript"
  chmod +x "$dir/osascript"
  sent() {
    rm -f "$dir/args"
    (cd "$dir/site" && printf '%s' "$1" | env -u NOTIFY_APP ${2:+NOTIFY_APP="$2"} PATH="$dir:$PATH" "$DOT/config/notify/notify.sh")
    cat "$dir/args" 2>/dev/null
  }
  said="$(sent '{"cwd":"/work/my app","message":"Allow \"rm\"?"}' 'Claude Code')"
  [[ $said == *'|Allow "rm"?|Claude Code · my app|' ]] || out="$out
a hook's message, project and name must reach the notification as they are, got: $said"
  said="$(sent 'Build done' '')"
  [[ $said == *'|Build done|site|' ]] || out="$out
plain text must be the message and the folder the title, got: $said"
  said="$(sent '' '')"
  [[ $said == *'|Needs your attention|site|' ]] || out="$out
with nothing to say it must still notify, got: $said"
  rm -rf "$dir"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}

zsh_rbenv() {
  local dir got
  dir="$(mktemp -d)"
  got="$(RBENV_ROOT="$dir" zsh -f -c "source '$DOT/config/zsh/dotfiles.zsh'; print -r -- \$path[1] \$+functions[rbenv]")"
  rm -rf "$dir"
  [ "$got" = "$dir/shims 1" ] || {
    echo "rbenv is not activated, got: $got"
    return 1
  }
}

zsh_helpers() {
  local rc="$DOT/config/zsh/dotfiles.zsh" dir got wanted
  dir="$(mktemp -d)"
  mkdir -p "$dir/brew/bin" "$dir/bin"
  printf '#!/bin/sh\n' >"$dir/brew/bin/fake"
  printf '#!/bin/sh\n' >"$dir/bin/plain"
  chmod +x "$dir/brew/bin/fake" "$dir/bin/plain"
  got="$(zsh -f -c "source '$rc'; HOMEBREW_PREFIX='$dir/brew'; path=('$dir/brew/bin' '$dir/bin'); command_origin fake plain nowhere; path_report")"
  rm -rf "$dir"
  wanted="Homebrew     fake -> $dir/brew/bin/fake
system/user  plain -> $dir/bin/plain
missing      nowhere (not found)
Homebrew     $dir/brew/bin
system/user  $dir/bin"
  [ "$got" = "$wanted" ] || {
    printf 'wanted:\n%s\ngot:\n%s\n' "$wanted" "$got"
    return 1
  }
}

quick() {
  local before marker
  before="$(lock_hash)"
  marker="$QUICK_STATE/started"
  touch "$marker"
  export XDG_STATE_HOME="$QUICK_STATE"
  check_silent "nvim starts without messages" nvim --headless "+qa"
  lua_check "the test harness: a crash fails only its case, stubs are undone" lib_check.lua
  check "every Lua module loads" perl -e 'alarm 120; exec @ARGV' nvim --headless -l "$DOT/tests/modules.lua"
  lua_check "Space c s copies the path, line:col and the code" share.lua
  lua_check "format on save, LaTeX builds, snippets" files.lua
  lua_check "core: startup loads only what it must, ui2 is still there, the dashboard q" core.lua
  lua_check "install: Mason lists, spell files, parsers" install.lua
  lua_check "code: the project's command and LSP progress" code.lua
  lua_check "code: python in every tool, debugpy" code_python.lua
  lua_check "code: clojure-lsp, the REPL, its tests" code_clojure.lua
  lua_check "workspace: the float style, waiting" workspace.lua
  lua_check "Space u toggles" toggles.lua
  lua_check "]e, the TeX, Clojure and Markdown keys, the preview, gq and the gr keys" keys.lua
  lua_check "treesitter highlight and indent per file type" treesitter.lua
  lua_check "org: the code block under the cursor" org.lua
  lua_check "the look: statusline, icons, the symbol bar" look.lua
  lua_check "reload from disk, last line, q, new folders, resize, quit beside the tree, which-key after a window shows another buffer" autocmds.lua
  if [ "$before" = "$(lock_hash)" ]; then
    pass "starting nvim leaves lazy-lock.json alone"
  else
    fail "starting nvim leaves lazy-lock.json alone" "the lockfile changed"
  fi
  mason_python
  if [ "$(nvim --headless -c 'lua io.write(vim.o.spellfile)' +qa 2>&1)" -ef "$DOT/config/nvim/spell/en.utf-8.add" ]; then
    pass "zg writes to the versioned word list"
  else
    fail "zg writes to the versioned word list" "spellfile is not config/nvim/spell/en.utf-8.add"
  fi
  local lls="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/mason/bin/lua-language-server"
  if [ -x "$lls" ]; then
    check "lua-language-server finds no undefined names or fields" lua_types "$lls"
  else
    skip "lua-language-server finds no undefined names or fields" "lua_ls is not installed by Mason"
  fi
  tool "stylua" stylua bash -c "cd '$DOT/config/nvim' && stylua --check . ../../tests"
  tool "shell syntax" bash bash -n "$DOT"/macos/*.sh "$DOT"/macos/*/*.sh "$DOT"/tests/*.sh "$DOT/config/nvim/dashboard/clock.sh" "$DOT"/config/claude/*.sh "$DOT"/config/notify/*.sh "$DOT/config/tmux/project.sh"
  check "zsh: Neovim is the editor" zsh -f -c "source '$DOT/config/zsh/dotfiles.zsh' && [[ \$EDITOR == nvim && \$VISUAL == nvim ]]"
  check "zsh: emacs keys, even with EDITOR=nvim inherited from a parent shell" env EDITOR=nvim VISUAL=nvim zsh -f -i -c "source '$DOT/config/zsh/dotfiles.zsh'; [[ \$(bindkey -lL main) == 'bindkey -A emacs main' ]]"
  check "zsh: Tab completes git in a shell, a script skips compinit" zsh_completion
  check "zsh: command_origin and path_report tell Homebrew from the system" zsh_helpers
  tool "zsh: rbenv's Ruby comes first on PATH" rbenv zsh_rbenv
  check "link.sh: a file in the way becomes a backup beside it" link_backup
  ghostty_config
  tool "link.sh: Claude Code gets our settings and keeps yours" python3 claude_settings_merge
  tool "claude: the status line shows the work and what it uses, in a worktree too" jq claude_statusline
  tool "notify: who calls, the project and the message, from JSON or plain text" jq notify_script
  tool "zsh: ls, ll and lt run eza in a shell, a script keeps ls" eza zsh_eza
  check "zsh: present opens a new Ghostty on top of the presentation profile" zsh_present
  tool "zsh: Ctrl-r, Ctrl-t and Alt-c run fzf in a shell, a script keeps zsh's keys" fzf zsh_fzf
  tool "zsh: suggestions, colors and z in a shell, none in a script" zoxide zsh_typing
  tool "git: delta shows a diff side by side" delta git_delta
  check "link.sh: a preference is set once, a plain-text git login is warned about" mac_preferences
  tool "zsh: a blank line between prompts, none above the first or after clear" starship zsh_prompt_gap
  tool "tmux: the config loads and git commit opens Neovim" tmux tmux_config
  tool "tmux: C-h/j/k/l cross panes and Neovim's windows both ways, prefix t toggles the scratch popup" tmux tmux_keys
  tool "tmux: prefix P opens a session per project, two of one name apart" tmux tmux_project
  tool "tmux: the config loads without whichkey-tmux" tmux tmux_without_whichkey
  tool "tmux: the whichkey step pulls its clone and refuses anything else" git tmux_whichkey_step
  tool "shfmt" shfmt shfmt -d "$DOT"/macos/*.sh "$DOT"/macos/*/*.sh "$DOT"/tests/*.sh "$DOT/config/nvim/dashboard/clock.sh" "$DOT"/config/claude/*.sh "$DOT"/config/notify/*.sh "$DOT/config/tmux/project.sh"
  tool "rumdl" rumdl rumdl check "$DOT" --config "$DOT/config/rumdl/rumdl.toml"
  check "the dashboard clock draws its digits and date" clock_frame
  check "macos/update.sh: newest stable nREPL, CIDER and zizmor go in their files" update_versions
  check "nvim -d on two folders (git difftool -d) shows the diff and starts no session" diff_session
  if [ -z "$(find "$REAL_STATE/nvim/sessions" -newer "$marker" 2>/dev/null)" ]; then
    pass "the quick tests leave your sessions alone"
  else
    fail "the quick tests leave your sessions alone" "a session was written to $REAL_STATE/nvim/sessions"
  fi
}

full() {
  have tmux || {
    skip "full tests" "tmux not installed"
    return
  }
  local before
  before="$(lock_hash)"
  setup
  install
  test_look
  test_windows
  test_tree
  test_lua
  test_run
  test_debug
  test_servers_per_language
  test_language_actions
  test_format
  test_project_command
  test_test_keys
  test_clojure
  test_markdown
  test_org
  test_org_run
  test_tex
  if [ "$before" = "$(lock_hash)" ]; then
    pass "the whole run leaves lazy-lock.json alone"
  else
    fail "the whole run leaves lazy-lock.json alone" "the lockfile changed"
  fi
}

quick
[ "$MODE" = quick ] || full

printf '\n%d passed, %d failed, %d skipped\n' "$PASSED" "$FAILED" "$SKIPPED"
[ "$FAILED" -eq 0 ]
