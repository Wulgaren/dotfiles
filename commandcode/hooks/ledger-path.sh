#!/usr/bin/env bash
# Print the requirements ledger path for one agent session. The SessionStart and
# Stop hooks both call this with the payload's session_id, so they agree on one
# file, and a chat never inherits another chat's lines. Handoff carries open
# lines into a fresh session.
set -euo pipefail

id="${1:-}"
if [ -z "$id" ]; then
  echo "ledger-path.sh: missing session id" >&2
  exit 1
fi
case "$id" in
  .* | *[!A-Za-z0-9._-]*)
    echo "ledger-path.sh: unsafe session id '$id'" >&2
    exit 1
    ;;
esac

mkdir -p "$HOME/.commandcode/ledgers"
printf '%s\n' "$HOME/.commandcode/ledgers/$id.md"
