#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../lib.sh"

link config/nvim "$HOME/.config/nvim"
link config/rumdl/rumdl.toml "$HOME/.config/rumdl/rumdl.toml"
link config/latex/latexmkrc "$HOME/.latexmkrc"
claude_deny config/claude/deny.json "$HOME/.claude/settings.json"
echo "Done."
