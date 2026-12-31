#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/../lib.sh"

link config/tmux/tmux.conf "$HOME/.config/tmux/tmux.conf"
link config/tmux/project.sh "$HOME/.config/tmux/project.sh"
link config/lazygit/config.yml "$HOME/Library/Application Support/lazygit/config.yml"
echo "Done."
