#!/usr/bin/env bash
input="$(cat)"
{
  IFS= read -r dir
  IFS= read -r session
  IFS= read -r model
  IFS= read -r effort
  IFS= read -r context
  IFS= read -r five_hours
  IFS= read -r week
  IFS= read -r added
  IFS= read -r removed
  IFS= read -r pr
  IFS= read -r review
} < <(jq -r 'def whole: if . == null then . else floor end;
  (.workspace.current_dir,
    (.session_name | if . then .[0:30] else . end),
    .model.display_name,
    .effort.level,
    (.context_window.used_percentage // 0 | floor),
    (.rate_limits.five_hour.used_percentage | whole),
    (.rate_limits.seven_day.used_percentage | whole),
    (.cost.total_lines_added // 0),
    (.cost.total_lines_removed // 0),
    .pr.number,
    .pr.review_state)
  | . // "" | tostring | gsub("[[:cntrl:]]"; " ")' <<<"$input")

paint() { printf '\033[%sm%s\033[0m' "$1" "$2"; }

gauge() {
  local color=32
  [ "$2" -ge 60 ] && color=33
  [ "$2" -ge 80 ] && color=31
  paint "$color" "$1 $2%"
}

branch="$(git -C "$dir" --no-optional-locks branch --show-current 2>/dev/null)"
common="$(git -C "$dir" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
project="$dir"
# why: inside a worktree the folder is named after the task, not the project
[[ $common == */.git ]] && project="${common%/.git}"

line="$(paint 34 "${project##*/}")"
if [ -n "$branch" ]; then
  changes="$(git -C "$dir" --no-optional-locks status --porcelain --untracked-files=all 2>/dev/null | wc -l)"
  [ "$changes" -gt 0 ] && branch="$branch ●$((changes))"
  line="$line $(paint 35 "($branch)")"
fi
if [ -n "$pr" ]; then
  case "$review" in
  approved) color=32 ;;
  changes_requested) color=31 ;;
  *) color=33 ;;
  esac
  line="$line · $(paint "$color" "PR #$pr${review:+ ${review//_/ }}")"
fi
printf '%s\n' "$line${session:+ · $session}"

line="$model${effort:+ $effort} · $(gauge context "$context")"
[ -n "$five_hours" ] && line="$line · $(gauge 5h "$five_hours")"
[ -n "$week" ] && line="$line · $(gauge 7d "$week")"
[ "$((added + removed))" -gt 0 ] && line="$line · $(paint 32 "+$added") $(paint 31 "-$removed")"
printf '%s\n' "$line"
