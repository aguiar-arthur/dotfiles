#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../lib.sh"

ZSHRC="$HOME/.zshrc"
BEGIN="# >>> dotfiles >>>"
END="# <<< dotfiles <<<"

zshrc() {
  touch "$ZSHRC"
  local base wanted
  base="$(awk -v b="$BEGIN" -v e="$END" '$0 == b { skip = 1; next } $0 == e { skip = 0; next } !skip' "$ZSHRC")"
  wanted="$(printf '%s\n\n%s\n%s\n%s' "$base" "$BEGIN" "[ -r \"$DOT/config/zsh/dotfiles.zsh\" ] && source \"$DOT/config/zsh/dotfiles.zsh\"" "$END" | sed '/./,$!d')"
  if [ "$wanted" = "$(cat "$ZSHRC")" ]; then
    say ok "$ZSHRC"
    return
  fi
  cp "$ZSHRC" "$ZSHRC.bak.$(date +%Y%m%d%H%M%S)"
  prune_backups "$ZSHRC"
  printf '%s\n' "$wanted" >"$ZSHRC"
  say zshrc "$ZSHRC sources config/zsh/dotfiles.zsh"
}

link config/starship/starship.toml "$HOME/.config/starship.toml"
link config/ghostty/config.ghostty "$HOME/.config/ghostty/config.ghostty"
link config/ghostty/presentation.ghostty "$HOME/.config/ghostty/presentation.ghostty"
link config/git/config "$HOME/.config/git/config"
link config/git/ignore "$HOME/.config/git/ignore"
zshrc
plain_git_login
echo "Done."
