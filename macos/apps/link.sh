#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../lib.sh"

link config/claude/CLAUDE.md "$HOME/.claude/CLAUDE.md"
link config/claude/statusline.sh "$HOME/.claude/statusline.sh"
link config/notify/notify.sh "$HOME/.config/notify/notify.sh"
claude_settings config/claude/settings.json "$HOME/.claude/settings.json"
preference KeyRepeat int 2
preference InitialKeyRepeat int 15
preference ApplePressAndHoldEnabled bool false
echo "Done."
