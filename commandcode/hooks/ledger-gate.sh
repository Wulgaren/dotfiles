#!/usr/bin/env bash
# Stop gate: block the turn while the requirements ledger has an unresolved line,
# sending those lines back to the model as revision feedback. A line tagged [ask]
# hands the decision to the user: it does not block, it surfaces the questions.
# No ledger file means nothing to check, so the hook costs nothing until a ledger
# is opened.
#
# Ledger format: a record header starts at column 0 with "<n>. " and carries the
# status tag right after the number. Continuation lines are indented, so a
# requirement may quote "1. First step" verbatim without creating a record.
#
# The retry fire is not short-circuited on .stop_hook_active: that would block
# once and then let an unresolved ledger through, which is the behaviour this
# gate exists to prevent. The engine caps Stop retries at 3 per turn, so a line
# the model cannot resolve ends the turn instead of looping.
set -eu

# A grunt worker answers one question and reports back; it does not own the
# planner's requirements. lib.sh sets GRUNT_WORKER=1 per invocation, so this
# skip cannot leak into a planner session.
[ "${GRUNT_WORKER:-}" = "1" ] && exit 0

input=$(cat)

# Hooks get COMMANDCODE_PROJECT_DIR; fall back to the payload's cwd.
project="${COMMANDCODE_PROJECT_DIR:-$(printf '%s' "$input" | jq -r '.cwd // empty')}"
ledger=$(bash "$(dirname "$0")/ledger-path.sh" "$project" 2>/dev/null) || ledger=""
if [ -z "$ledger" ]; then
  echo "Could not resolve the requirements ledger path for $project." >&2
  exit 2
fi
# A dangling symlink or a directory at the ledger path is a broken setup, not an
# absent ledger, so it fails loud instead of passing the turn.
if { [ -e "$ledger" ] || [ -L "$ledger" ]; } && [ ! -f "$ledger" ]; then
  echo "The ledger path $ledger is not a regular file." >&2
  exit 2
fi
[ -f "$ledger" ] || exit 0

# Headers only: column 0, number, then the tag. grep 1 means "no headers" (an
# empty ledger has nothing to reconcile); 2 is a read error and must fail loud.
status=0
lines=$(grep -E '^[0-9]+[.)]' "$ledger") || status=$?
if [ "$status" -ge 2 ]; then
  echo "Could not read the requirements ledger at $ledger." >&2
  exit 2
fi
[ -n "$lines" ] || exit 0

# Resolved tags. Every one carries a value, and a value must not start with ']',
# so a bare tag stays unresolved and keeps blocking by design — otherwise a bare
# "[met]" becomes the same free pass that "[changed: reason]" used to be:
#   [met: evidence]  done, and this is how you checked it
#   [not met: why]   checked, and it cannot or should not be done
#   [ask: question]  escalated: the user decides
# Anything after the closing bracket is ignored, so verbatim requirement text
# cannot resolve a line.
value='[[:space:]]*[^][[:space:]][^]]*'
closed="^[0-9]+[.)][[:space:]]*\\[(met:${value}|not met:${value}|ask:${value})\\]"

status=0
unresolved=$(printf '%s\n' "$lines" | grep -vE "$closed") || status=$?
if [ "$status" -ge 2 ]; then
  echo "Could not filter the requirements ledger at $ledger." >&2
  exit 2
fi

if [ -n "$unresolved" ]; then
  {
    echo "The requirements ledger still has unresolved lines ($ledger):"
    printf '%s\n' "$unresolved" | head -20
    echo
    echo "Resolve each one:"
    echo "  [met: evidence]  you did it, and how you checked it this session"
    echo "  [not met: why]   you checked, and it cannot or should not be done"
    echo "  [ask: question]  the user decides"
    echo
    echo "Use [ask] for a line you cannot evaluate — no context from an earlier"
    echo "session, a change that alters what the user asked for, or a conflict you"
    echo "cannot settle. Never invent a reason to close a line you did not check."
  } >&2
  exit 2
fi

# Everything is resolved. Put the escalations in front of the user, who is the
# only one who can answer them.
questions=$(printf '%s\n' "$lines" \
  | sed -nE 's/^[0-9]+[.)][[:space:]]*\[ask:[[:space:]]*([^]]*)\].*/\1/p' | head -20) || questions=""
[ -n "$questions" ] || exit 0

jq -n --arg q "$questions" '{
  systemMessage: ("The agent needs a decision from you:\n" + $q)
}'
exit 0
