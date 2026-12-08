#!/usr/bin/env bash
# Fixture test for guard-read. Feeds PreToolUse JSON to the guard and checks
# the verdict: exit 2 is a deny, 0 is an allow, and every deny must point at
# bulk-read or rg. Exits 1 when any case fails.
# usage: guard-read.test.sh [path-to-guard-read]   (default: the sibling guard-read)
guard="${1:-$(dirname "$0")/guard-read}"; d="$(mktemp -d)"; fail=0
seq 1 300  > "$d/small.txt"; seq 1 450 > "$d/mid.txt"; seq 1 1200 > "$d/big.txt"
read_json() { local extra="${2:-}"; [[ -z "$extra" ]] && extra='{}'; jq -nc --arg f "$1" --argjson extra "$extra" '{tool_name:"Read",tool_input:({file_path:$f}+$extra)}'; }
bash_json() { jq -nc --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c}}'; }
agent_json() { local s="${2:-}"; if [[ -z "$s" ]]; then jq -nc --arg t "$1" '{tool_name:$t,tool_input:{description:"find the auth flow",prompt:"..."}}'; else jq -nc --arg t "$1" --arg s "$s" '{tool_name:$t,tool_input:{subagent_type:$s,description:"find the auth flow",prompt:"..."}}'; fi; }
expect() { # expect <deny|allow> <name> <json> [env...]
  local want="$1" name="$2" json="$3"; shift 3
  local err; err="$(env -u GRUNT_MIN_LINES -u GRUNT_OFF "$@" "$guard" <<<"$json" 2>&1 >/dev/null)"; local rc=$?
  local got=allow; [[ $rc -eq 2 ]] && got=deny
  if [[ "$got" != "$want" ]]; then echo "FAIL $name: want $want, got $got (rc=$rc)"; fail=1
  elif [[ "$want" == deny && "$err" != *bulk-read* && "$err" != *"use rg"* ]]; then echo "FAIL $name: deny message lacks bulk-read pointer"; fail=1
  else echo "ok   $name"; fi
}
expect deny  "Read whole 450-line file"            "$(read_json "$d/mid.txt")"
expect allow "Read whole 300-line file"            "$(read_json "$d/small.txt")"
expect allow "Read whole 450 with GRUNT_MIN_LINES=1000" "$(read_json "$d/mid.txt")" GRUNT_MIN_LINES=1000
expect allow "Read range limit 100"                "$(read_json "$d/big.txt" '{"offset":1,"limit":100}')"
expect deny  "Read range limit 500"                "$(read_json "$d/big.txt" '{"offset":1,"limit":500}')"
expect allow "Read offset 1000 to end (201 lines)" "$(read_json "$d/big.txt" '{"offset":1000}')"
expect deny  "Read offset 100 to end (1101 lines)" "$(read_json "$d/big.txt" '{"offset":100}')"
expect allow "sed -n 100,260p"                     "$(bash_json "sed -n '100,260p' $d/big.txt")"
expect deny  "sed -n 1,500p"                       "$(bash_json "sed -n '1,500p' $d/big.txt")"
expect deny  "sed -n 1,500p unquoted"              "$(bash_json "sed -n 1,500p $d/big.txt")"
expect deny  "sed -n two ranges, second 501"       "$(bash_json "sed -n '1,100p;300,800p' $d/big.txt")"
expect allow "sed -n 900,\$p (301 lines)"          "$(bash_json "sed -n '900,\$p' $d/big.txt")"
expect deny  "sed -n 500,\$p (701 lines)"          "$(bash_json "sed -n '500,\$p' $d/big.txt")"
expect allow "sed -n 1,999p on 300-line file"      "$(bash_json "sed -n '1,999p' $d/small.txt")"
expect deny  "chain with one big sed range"        "$(bash_json "sed -n '1,100p' $d/small.txt && sed -n '1,450p' $d/big.txt")"
expect allow "GRUNT_OFF=1 prefix skips guard"      "$(bash_json "GRUNT_OFF=1 sed -n '1,500p' $d/big.txt")"
expect deny  "Agent Explore"                       "$(agent_json Agent Explore)"
expect deny  "Task Explore"                        "$(agent_json Task Explore)"
expect allow "Agent general-purpose"               "$(agent_json Agent general-purpose)"
expect allow "Agent without subagent_type"         "$(agent_json Agent '')"
# Per-session budget: range reads of one file over MIN_LINES add up within a session.
mkdir -p "$d/tmp"; S="TMPDIR=$d/tmp"
sread() { jq -nc --arg s "$1" --arg f "$2" --argjson o "$3" --argjson l "$4" '{session_id:$s,tool_name:"Read",tool_input:{file_path:$f,offset:$o,limit:$l}}'; }
ssed()  { jq -nc --arg s "$1" --arg c "$2" '{session_id:$s,tool_name:"Bash",tool_input:{command:$c}}'; }
sedit() { jq -nc --arg s "$1" --arg t "$2" --arg f "$3" '{session_id:$s,tool_name:$t,tool_input:{file_path:$f}}'; }
expect allow "session A: first 300-line range"      "$(sread A "$d/big.txt" 1 300)" "$S"
expect deny  "session A: second range pushes past 400" "$(sread A "$d/big.txt" 301 300)" "$S"
expect allow "session A: 100 more still fits (denied read not counted)" "$(sread A "$d/big.txt" 301 100)" "$S"
expect deny  "session A: sed range counts toward the same budget" "$(ssed A "sed -n '500,550p' $d/big.txt")" "$S"
expect allow "session B: own budget"                "$(sread B "$d/big.txt" 1 300)" "$S"
expect allow "session A: other big file has own budget" "$(sread A "$d/mid.txt" 1 300)" "$S"
expect allow "session A: Edit on big.txt"           "$(sedit A Edit "$d/big.txt")" "$S"
expect allow "session A: after Edit, budget resets" "$(sread A "$d/big.txt" 500 300)" "$S"
expect allow "session C: Write resets too (setup)"  "$(sread C "$d/big.txt" 1 400)" "$S"
expect allow "session C: Write on big.txt"          "$(sedit C Write "$d/big.txt")" "$S"
expect allow "session C: after Write, budget resets" "$(sread C "$d/big.txt" 1 300)" "$S"
expect allow "small file re-read 3x stays allowed (1)" "$(sread D "$d/small.txt" 1 300)" "$S"
expect allow "small file re-read 3x stays allowed (2)" "$(sread D "$d/small.txt" 1 300)" "$S"
expect allow "small file re-read 3x stays allowed (3)" "$(sread D "$d/small.txt" 1 300)" "$S"
expect allow "no session_id: no budget"             "$(read_json "$d/big.txt" '{"offset":1,"limit":300}')" "$S"
expect allow "no session_id: no budget (again)"     "$(read_json "$d/big.txt" '{"offset":301,"limit":300}')" "$S"
# The capped command must not wait on stdin: a pathless rg searches stdin when
# it is not a terminal, and the Bash tool's stdin is a pipe that never closes.
wrapped="$(env -u GRUNT_OFF "$guard" <<<"$(bash_json "cd $d && rg -n zzz_absent")" | jq -r '.hookSpecificOutput.updatedInput.command // empty')"
if [[ -z "$wrapped" ]]; then echo "FAIL pathless rg: guard did not cap it"; fail=1
else
  start=$SECONDS; bash -c "$wrapped" >/dev/null 2>&1 < <(sleep 5)
  if (( SECONDS - start >= 4 )); then echo "FAIL pathless rg: capped command waited on stdin"; fail=1; else echo "ok   pathless rg: capped command ignores stdin"; fi
fi
# Auto mode rejects a hook rewrite that carries no decision and makes the agent
# resend it, so noisy commands go uncapped there. Read-shaped caps send "allow"
# and stay capped.
capped() { # capped <yes|no> <name> <command> [permission_mode]
  local out; out="$(env -u GRUNT_OFF "$guard" <<<"$(jq -nc --arg c "$3" --arg m "${4:-default}" '{tool_name:"Bash",permission_mode:$m,tool_input:{command:$c}}')" | jq -r '.hookSpecificOutput.updatedInput.command // empty')"
  local got=no; [[ -n "$out" ]] && got=yes
  if [[ "$got" != "$1" ]]; then echo "FAIL $2: want capped=$1, got $got"; fail=1; else echo "ok   $2"; fi
}
capped yes "noisy command capped in default mode" "cd $d && ls"
capped no  "noisy command uncapped in auto mode"  "cd $d && ls" auto
capped yes "read-shaped command capped in auto mode" "rg -n zzz $d" auto
rm -rf "$d"; exit $fail
