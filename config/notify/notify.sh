#!/usr/bin/env bash
input=""
[ -t 0 ] || input="$(cat)"
message="$input"
dir="$PWD"
if jq -e 'type == "object"' <<<"$input" >/dev/null 2>&1; then
  message="$(jq -r '.message // empty' <<<"$input")"
  dir="$(jq -r --arg here "$PWD" '.cwd // $here' <<<"$input")"
fi
title="${NOTIFY_APP:+$NOTIFY_APP · }${dir##*/}"
# why: passed as arguments, so a quote in a message is never read as AppleScript
osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title (item 2 of argv)' \
  -e 'end run' "${message:-Needs your attention}" "$title"
