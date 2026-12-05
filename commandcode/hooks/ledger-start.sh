#!/usr/bin/env bash
# SessionStart hook: give the agent its requirements ledger path and the ledger
# rules, since the agent's shell has no session id. The rules live here, not in
# the shared AGENT.md, so only agents running this hook (Command Code) pay for
# them. The Stop hook derives the same path from the payload, so both agree on
# one file.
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

# read -d '' instead of $(cat <<EOF): macOS bash 3.2 mis-parses apostrophes in
# a heredoc inside command substitution. read returns 1 at EOF, hence || true.
read -r -d '' rules <<EOF || true
# Requirements ledger

This chat's ledger is $path. At task start, add one numbered line per requirement from the user or a handoff note, copied verbatim (UI wording, ordering, "do X, not Y"): \`<n>. [open] <the requirement>\`. Append after every later message that adds or changes a requirement.

Resolve a line by replacing its \`[open]\` tag, leaving the verbatim text untouched. Every tag carries a value, because a bare tag is a free pass:

- \`[met: evidence]\`: done, and how you checked it this session.
- \`[not met: why]\`: you checked, and it cannot or should not be done.
- \`[ask: question]\`: the user decides.

\`[ask]\` is the answer to a line the user must settle: a change that alters what they asked for, a conflict you cannot resolve, or any question your reply puts to them. It ends your turn and shows the user the question. Closing such a line yourself is the one failure this ledger exists to prevent; the gate reads tags, not reasons, so an invented \`[not met: why]\` looks identical to an earned one.

A record starts at column 0; indent any continuation line, so quoted numbered text does not read as a new requirement. Before the final reply, read the ledger back and reconcile every line; the Stop hook blocks the turn while any line is still unresolved.
EOF

jq -n --arg r "$rules" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$r}}'
