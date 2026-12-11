#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../lib.sh"

claude_deny config/claude/deny.json "$HOME/.claude/settings.json"
echo "Done."
