#!/usr/bin/env bash
# Fixture test for guard-write. Feeds PreToolUse JSON to the guard and checks
# the verdict: exit 2 is a deny, 0 is an allow, and every deny must point at
# code-write. Exits 1 when any case fails.
# usage: guard-write.test.sh [path-to-guard-write]   (default: the sibling guard-write)
guard="${1:-$(dirname "$0")/guard-write}"; d="$(mktemp -d)"; fail=0
lines() { seq 1 "$1" | sed 's/^/line /'; }
seq 1 100 > "$d/existing.txt"

edit_json() { jq -nc --arg f "$1" --arg o "$2" --arg n "$3" '{tool_name:"Edit",tool_input:{file_path:$f,old_string:$o,new_string:$n}}'; }
write_json() { jq -nc --arg f "$1" --arg c "$2" '{tool_name:"Write",tool_input:{file_path:$f,content:$c}}'; }
multi_json() { # multi_json <file> <old1> <new1> <old2> <new2>
  jq -nc --arg f "$1" --arg o1 "$2" --arg n1 "$3" --arg o2 "$4" --arg n2 "$5" \
    '{tool_name:"MultiEdit",tool_input:{file_path:$f,edits:[{old_string:$o1,new_string:$n1},{old_string:$o2,new_string:$n2}]}}'
}
expect() { # expect <deny|allow> <name> <json> [env...]
  local want="$1" name="$2" json="$3"; shift 3
  local err rc
  err="$(env -u GRUNT_WRITE_LINES -u GRUNT_OFF "$@" "$guard" <<<"$json" 2>&1 >/dev/null)"; rc=$?
  local got=allow; [[ $rc -eq 2 ]] && got=deny
  if [[ "$got" != "$want" ]]; then echo "FAIL $name: want $want, got $got (rc=$rc)"; fail=1
  elif [[ "$want" == deny && "$err" != *code-write* ]]; then echo "FAIL $name: deny message lacks code-write pointer"; fail=1
  else echo "ok   $name"; fi
}
expect deny  "new file, 25 code lines"                 "$(write_json "$d/new.txt" "$(lines 25)")"
expect allow "new file, 20 code lines (limit is over)" "$(write_json "$d/new20.txt" "$(lines 20)")"
expect allow "new file, 25 lines but 15 blank"         "$(write_json "$d/blanks.txt" "$(seq 1 25 | sed 's/.*//')")"
expect deny  "edit inserts 25 lines"                   "$(edit_json "$d/existing.txt" "$(lines 5)" "$(lines 30)")"
expect allow "edit rewrites 60 lines, 2 changed"       "$(edit_json "$d/existing.txt" "$(lines 60)" "$(lines 60 | sed 's/^line 10$/changed 10/; s/^line 40$/changed 40/')")"
expect allow "edit changes one line in 100-line block" "$(edit_json "$d/existing.txt" "$(lines 100)" "$(lines 100 | sed 's/^line 50$/changed 50/')")"
expect allow "write existing 100-line file, 2 changed" "$(write_json "$d/existing.txt" "$(seq 1 100 | sed 's/^10$/changed 10/; s/^90$/changed 90/')")"
expect deny  "write replaces 100 lines with 60 new"    "$(write_json "$d/existing.txt" "$(seq 1 60 | sed 's/^/fresh /')")"
expect deny  "multi-edit adds 15+15"                   "$(multi_json "$d/existing.txt" "$(lines 5)" "$(lines 20)" "$(lines 5 | sed 's/^/x/')" "$(lines 20 | sed 's/^/x/')")"
expect allow "multi-edit adds 10+5"                    "$(multi_json "$d/existing.txt" "$(lines 5)" "$(lines 15)" "$(lines 5 | sed 's/^/x/')" "$(lines 10 | sed 's/^/x/')")"
expect allow "GRUNT_OFF=1 skips the guard"             "$(write_json "$d/new.txt" "$(lines 25)")" GRUNT_OFF=1
expect deny  "GRUNT_WRITE_LINES=5, 6 lines"            "$(write_json "$d/new6.txt" "$(lines 6)")" GRUNT_WRITE_LINES=5
expect allow "GRUNT_WRITE_LINES=5, 5 lines"            "$(write_json "$d/new5.txt" "$(lines 5)")" GRUNT_WRITE_LINES=5
expect allow "non-write tool passes through"           "$(jq -nc '{tool_name:"Read",tool_input:{file_path:"x"}}')"
rm -rf "$d"; exit $fail
