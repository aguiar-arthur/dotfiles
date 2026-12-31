#!/usr/bin/env bash
set -uo pipefail

projects() {
  zoxide query --list 2>/dev/null | while IFS= read -r dir; do
    [ -e "$dir/.git" ] && printf '%s\n' "$dir"
  done
}

open_session() {
  local name path
  while IFS=: read -r name path; do
    [ "$path" = "$1" ] && [ "$name" != scratch ] && printf '%s\n' "$name" && return
  done < <(tmux -u list-sessions -F '#{session_name}:#{session_path}' 2>/dev/null)
}

new_session() {
  local dir="$1" name parent
  name="${dir##*/}"
  name="${name//[.:]/_}"
  if tmux has-session -t "=$name" 2>/dev/null; then
    parent="${dir%/*}"
    parent="${parent##*/}"
    name="${parent//[.:]/_}_$name"
  fi
  tmux new-session -d -s "$name" -c "$dir" && printf '%s\n' "$name"
}

found="$(projects)"
if [ -z "$found" ]; then
  tmux display-message "No git project known to zoxide yet: cd into one first"
  exit 0
fi
dir="$(FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:---color=16}" fzf --prompt='project> ' <<<"$found")" || exit 0
name="$(open_session "$dir")"
[ -n "$name" ] || name="$(new_session "$dir")" || exit 1
tmux switch-client -t "=$name"
