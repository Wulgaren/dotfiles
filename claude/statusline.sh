#!/bin/sh
# Claude Code statusline.
#
# Prints: rate limits | model | path (branch)
#
# Reads the status JSON that Claude Code sends on stdin. The git branch is not
# part of that JSON, so it is looked up with git in the current directory.

input=$(cat)

raw=$(printf '%s' "$input" | jq -r '.workspace.current_dir // .cwd // empty')
model=$(printf '%s' "$input" | jq -r '.model.display_name // .model.id // empty')

dir="$raw"
case "$dir" in
  "$HOME"*) dir="~${dir#"$HOME"}" ;;
esac

branch=''
[ -n "$raw" ] && branch=$(git -C "$raw" branch --show-current 2>/dev/null)

right="$dir"
[ -n "$branch" ] && right="$right ($branch)"

# Local time from an epoch, on either BSD (macOS) or GNU (Linux) date.
fmt_time() {
  date -r "$1" "$2" 2>/dev/null || date -d "@$1" "$2" 2>/dev/null
}

f=$(printf '%s' "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
fr=$(printf '%s' "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
w=$(printf '%s' "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
wr=$(printf '%s' "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')

limits=''
[ -n "$f" ] && limits="5h $(printf '%.0f' "$f")%"
[ -n "$f" ] && [ -n "$fr" ] && limits="$limits (resets $(fmt_time "$fr" +%H:%M))"

if [ -n "$w" ]; then
  s="7d $(printf '%.0f' "$w")%"
  [ -n "$wr" ] && s="$s (resets $(fmt_time "$wr" '+%a %H:%M'))"
  limits="${limits:+$limits | }$s"
fi

# Sessions started with the `deepseek` launcher talk to Command Code, which
# serves no claude.ai rate limits, so read its windows from the Command Code
# API. Cached for a minute: Claude Code reruns the statusline after every turn.
commandcode_limits() {
  cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/claude-statusline"
  cache="$cache_dir/commandcode"
  if [ -n "$(find "$cache" -mmin -1 2>/dev/null)" ]; then
    cat "$cache"
    return
  fi

  # Same key lookup as the launcher, so the numbers match the account paying
  # for the session.
  key="${ANTHROPIC_AUTH_TOKEN:-${COMMAND_CODE_API_KEY:-}}"
  if [ -z "$key" ] && [ -r "$HOME/.config/commandcode/key" ]; then
    key=$(tr -d '[:space:]' <"$HOME/.config/commandcode/key")
  fi
  if [ -z "$key" ] && [ -r "$HOME/.commandcode/auth.json" ]; then
    key=$(jq -r '.apiKey // empty' "$HOME/.commandcode/auth.json" 2>/dev/null)
  fi
  [ -n "$key" ] || return 0

  line=$(curl -fsS --max-time 5 -H "Authorization: Bearer $key" \
    https://api.commandcode.ai/v1/billing/credits 2>/dev/null |
    jq -r '
      def pct($w): ($w.used / $w.cap * 100) | round;
      def at($w; $fmt): ($w.resetAt / 1000 | floor) | strflocaltime($fmt);
      "5h \(pct(.windowLimits.fiveHour))% (resets \(at(.windowLimits.fiveHour; "%H:%M")))"
      + " | 7d \(pct(.windowLimits.weekly))% (resets \(at(.windowLimits.weekly; "%a %H:%M")))"
    ' 2>/dev/null)
  [ -n "$line" ] || return 0

  mkdir -p "$cache_dir" && printf '%s\n' "$line" >"$cache"
  printf '%s\n' "$line"
}

case "${ANTHROPIC_BASE_URL:-}" in
  *commandcode.ai*) limits=$(commandcode_limits) ;;
esac

line="$limits"
[ -n "$model" ] && line="${line:+$line | }$model"
[ -n "$right" ] && line="${line:+$line | }$right"

printf '%s\n' "$line"
