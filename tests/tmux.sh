tmux_config() {
  local sock="dotfiles-tmux-check-$$" status=0
  GIT_EDITOR=true tmux -L "$sock" -f /dev/null new-session -d \; source-file "$DOT/config/tmux/tmux.conf" || status=1
  if [ "$status" = 0 ] && tmux -L "$sock" show-environment -g GIT_EDITOR >/dev/null 2>&1; then
    echo "GIT_EDITOR reaches the panes, so git commit would not open Neovim"
    status=1
  fi
  tmux -L "$sock" kill-server 2>/dev/null
  return "$status"
}

tmux_until() {
  for _ in $(seq 50); do
    "$@" && return 0
    sleep 0.2
  done
  return 1
}

tmux_keys() {
  local -a t=(tmux -L "dotfiles-tmux-keys-$$")
  local left right file out=""
  active() { [ "$("${t[@]}" display -p -t main '#{pane_id}')" = "$1" ]; }
  runs_nvim() { [ "$("${t[@]}" display -p -t "$right" '#{pane_current_command}')" = nvim ]; }
  screen_shows() { "${t[@]}" capture-pane -p -t "$right" | grep -q "$1"; }
  clients() { [ "$("${t[@]}" list-clients | wc -l | tr -d ' ')" = "$1" ]; }
  # why: send-keys -K goes past a popup, and tmux then acts on the wrong client
  typed() { printf "$1" >&3; }
  "${t[@]}" -f "$DOT/config/tmux/tmux.conf" new-session -d -x 120 -y 30 -s main sh
  left="$("${t[@]}" display -p -t main '#{pane_id}')"
  file="$QUICK_STATE/nav.txt"
  printf 'navigation\n' >"$file"
  right="$("${t[@]}" split-window -h -P -F '#{pane_id}' -t main "env XDG_STATE_HOME='$QUICK_STATE' nvim -n -i NONE '$file'")"
  mkfifo "$QUICK_STATE/keys"
  exec 3<>"$QUICK_STATE/keys"
  script -q /dev/null env TERM=xterm-256color "${t[@]}" attach -t main >/dev/null 2>&1 3>&- < <(exec cat "$QUICK_STATE/keys" 3>&-) &
  tmux_until clients 1 || out="$out
no client attached"
  tmux_until runs_nvim || out="$out
Neovim did not start in the right pane"
  "${t[@]}" select-pane -t "$left"
  typed '\014'
  tmux_until active "$right" || out="$out
C-l in a shell does not move to the pane on the right"
  tmux_until screen_shows navigation || out="$out
Neovim did not show the file"
  typed ':nnoremap <S-CR> ishift-enter-arrived<Esc>\r'
  sleep 0.5
  typed '\033[13;2u'
  tmux_until screen_shows shift-enter-arrived || out="$out
Shift-Enter reaches Neovim as Enter"
  typed ':vsplit\r'
  sleep 0.5
  typed '\010'
  sleep 0.5
  active "$right" || out="$out
C-h in Neovim's right window left the pane instead of moving to its left window"
  typed '\010'
  tmux_until active "$left" || out="$out
C-h in Neovim's leftmost window did not move to the tmux pane on the left"
  typed '\002t'
  tmux_until clients 2 || out="$out
prefix t opens no scratch popup"
  sleep 0.5
  [ "$("${t[@]}" show -t scratch -v status 2>&1)" = off ] || out="$out
the scratch session shows a status bar"
  typed '\002t'
  tmux_until clients 1 || out="$out
prefix t in the popup does not close it"
  [ "$("${t[@]}" list-clients -F '#{session_name}')" = main ] || out="$out
closing the popup detached the client behind it"
  "${t[@]}" has-session -t scratch 2>/dev/null || out="$out
closing the popup ended the scratch session"
  "${t[@]}" kill-server 2>/dev/null
  exec 3>&-
  rm -f "$QUICK_STATE/keys"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}

tmux_project() {
  local -a t=(tmux -L "dotfiles-tmux-project-$$")
  local dir out=""
  dir="$(cd "$(mktemp -d)" && pwd -P)"
  mkdir -p "$dir/bin" "$dir/home/.config/tmux" "$dir/one/app.v2/.git" "$dir/two/app.v2/.git" "$dir/plain"
  ln -s "$DOT/config/tmux/project.sh" "$dir/home/.config/tmux/project.sh"
  printf '#!/bin/sh\ncat "%s/known"\n' "$dir" >"$dir/bin/zoxide"
  printf '#!/bin/sh\ncat >"%s/offered"\ncat "%s/choice"\n' "$dir" "$dir" >"$dir/bin/fzf"
  chmod +x "$dir/bin/zoxide" "$dir/bin/fzf"
  printf '%s\n' "$dir/one/app.v2" "$dir/plain" "$dir/two/app.v2" >"$dir/known"
  on() { [ "$("${t[@]}" list-clients -F '#{session_name}')" = "$1" ]; }
  attached() { [ -n "$("${t[@]}" list-clients)" ]; }
  pick() {
    echo "$1" >"$dir/choice"
    printf '\002P' >&3
    tmux_until on "$2" || out="$out
prefix P on $1 did not switch to the session $2"
    sleep 0.5
  }
  HOME="$dir/home" PATH="$dir/bin:$PATH" "${t[@]}" -f "$DOT/config/tmux/tmux.conf" new-session -d -s main sh
  "${t[@]}" set -g default-shell /bin/sh
  mkfifo "$dir/keys"
  exec 3<>"$dir/keys"
  script -q /dev/null env TERM=xterm-256color "${t[@]}" attach -t main >/dev/null 2>&1 3>&- < <(exec cat "$dir/keys" 3>&-) &
  tmux_until attached || out="$out
no client attached"
  pick "$dir/one/app.v2" app_v2
  grep -q plain "$dir/offered" && out="$out
a folder that is not a repository was offered"
  pick "$dir/two/app.v2" two_app_v2
  pick "$dir/one/app.v2" app_v2
  [ "$("${t[@]}" list-sessions | wc -l | tr -d ' ')" = 3 ] || out="$out
opening a project again made another session"
  "${t[@]}" kill-server 2>/dev/null
  exec 3>&-
  rm -rf "$dir"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}

tmux_without_whichkey() {
  local home sock="dotfiles-tmux-bare-$$" status=0 prefix
  home="$(mktemp -d)"
  HOME="$home" tmux -L "$sock" -f /dev/null new-session -d \; source-file "$DOT/config/tmux/tmux.conf" || status=1
  prefix="$(tmux -L "$sock" show -gv prefix 2>&1)"
  tmux -L "$sock" kill-server 2>/dev/null
  rm -rf "$home"
  [ "$status" = 0 ] || {
    echo "tmux.conf fails to load without ~/.config/tmux/plugins/whichkey-tmux"
    return 1
  }
  [ "$prefix" = C-b ] || {
    echo "without the plugin the prefix is $prefix, not C-b"
    return 1
  }
}

tmux_whichkey_step() {
  local home dir upstream out=""
  home="$(mktemp -d)"
  dir="$home/.config/tmux/plugins/whichkey-tmux"
  mkdir -p "$dir"
  echo keep >"$dir/file"
  HOME="$home" "$DOT/macos/tmux/whichkey.sh" >/dev/null 2>&1 && out="$out
a folder that is not the plugin was accepted"
  [ "$(cat "$dir/file" 2>/dev/null)" = keep ] || out="$out
a folder that is not the plugin was changed"
  rm -rf "$dir"
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" remote add origin https://example.com/other.git
  HOME="$home" "$DOT/macos/tmux/whichkey.sh" >/dev/null 2>&1 && out="$out
a clone of another repository was accepted"
  rm -rf "$dir"
  upstream="$home/src/aguiar-arthur/whichkey-tmux"
  git init -q "$upstream"
  printf '#!/bin/sh\n' >"$upstream/whichkey.tmux"
  chmod +x "$upstream/whichkey.tmux"
  git -C "$upstream" add whichkey.tmux
  git -C "$upstream" -c user.name=t -c user.email=t commit -qm one
  git clone -q "$upstream" "$dir"
  git -C "$upstream" -c user.name=t -c user.email=t commit -q --allow-empty -m two
  HOME="$home" "$DOT/macos/tmux/whichkey.sh" >/dev/null 2>&1 || out="$out
an existing clone of the plugin was not accepted"
  [ "$(git -C "$dir" rev-parse HEAD)" = "$(git -C "$upstream" rev-parse HEAD)" ] || out="$out
an existing clone of the plugin was not pulled"
  rm -rf "$home"
  [ -z "$out" ] || {
    echo "${out#$'\n'}"
    return 1
  }
}
