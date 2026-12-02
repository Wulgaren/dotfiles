#!/usr/bin/env bash
# Focus Discord from skhd without the Squirrel launcher stub flash.
#
# `open -a Discord` / `open -b com.hnc.Discord` resolve to the /Applications
# launcher stub, which starts, hands off to the real build, then quits -- a
# visible flash on every press. And `open <versioned bundle>` is a no-op while
# the app is already running, so it never raises the window. So:
#   - running      -> ask the live instance to activate (no stub involved)
#   - not running  -> open the versioned bundle directly (no stub either)
set -euo pipefail

base="$HOME/Library/Application Support/discord"

if pgrep -f 'Application Support/discord/app-.*/Discord.app/Contents/MacOS/Discord$' >/dev/null; then
  exec osascript -e 'tell application id "com.hnc.Discord" to activate'
fi

# Highest app-<version> wins, so this survives Discord's self-updates.
app=$(ls -d "$base"/app-[0-9]*/Discord.app 2>/dev/null | sort -V | tail -n 1)
if [ -n "$app" ]; then
  exec open "$app"
fi

exec open -b com.hnc.Discord
