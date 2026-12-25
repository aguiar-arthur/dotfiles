#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../lib.sh"

claude_deny config/claude/deny.json "$HOME/.claude/settings.json"
preference KeyRepeat int 2
preference InitialKeyRepeat int 15
preference ApplePressAndHoldEnabled bool false
echo "Done."
