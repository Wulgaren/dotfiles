#!/usr/bin/env bash
# SessionStart hook: tell the agent its requirements ledger path, since the
# agent's shell has no session id. The Stop hook derives the same path from the
# payload, so both agree on one file.
set -eu

# A grunt worker answers one question and reports back; it owns no ledger.
[ "${GRUNT_WORKER:-}" = "1" ] && exit 0

input=$(cat)
session=$(printf '%s' "$input" | jq -r '.session_id // empty')
path=$(bash "$(dirname "$0")/ledger-path.sh" "$session" 2>/dev/null) || path=""
if [ -z "$path" ]; then
  echo "Could not resolve the requirements ledger path for session '$session'." >&2
  exit 2
fi

jq -n --arg p "$path" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:("Requirements ledger: "+$p)}}'
