#!/usr/bin/env bash
# Fixture test for review-branch. Builds a throwaway repo with a feature
# branch and stubs command-code on PATH, so the reviewer chain runs
# without a model. Exits 1 when any case fails.
# usage: review-branch.test.sh [path-to-review-branch]   (default: the sibling review-branch)
review="${1:-$(dirname "$0")/review-branch}"
# The cases run from inside the temp repo, so the path must be absolute.
review="$(cd "$(dirname "$review")" && pwd)/$(basename "$review")"
d="$(mktemp -d)"; fail=0
repo="$d/repo"
git init -q -b master "$repo"
git -C "$repo" config user.name test
git -C "$repo" config user.email test@example.com
printf 'base\n' >"$repo/file.txt"
git -C "$repo" add file.txt
git -C "$repo" commit -q -m base
git -C "$repo" checkout -q -b feature
printf 'MARKER_LINE\n' >"$repo/file.txt"
git -C "$repo" add file.txt
git -C "$repo" commit -q -m feature

bin="$d/bin"; stub="$d/stub"; mkdir -p "$bin" "$stub"
cat >"$bin/command-code" <<'EOF'
#!/usr/bin/env bash
cat >"$STUB_DIR/cc.prompt"
printf '%s\n' "$*" >"$STUB_DIR/cc.args"
if [[ -n "${CC_EXIT:-}" ]]; then exit "$CC_EXIT"; fi
if [[ -n "${CC_HANG:-}" ]]; then exec sleep 60; fi
jq -nc --arg t "${CC_REPLY:-}" '{type:"result",subtype:"success",finalText:$t,usage:{inputTokens:1,outputTokens:1}}'
EOF
chmod +x "$bin/command-code"
export PATH="$bin:$PATH" STUB_DIR="$stub" GRUNT_LOG="$d/grunt.log"
export CC_REPLY=""

out=""; err=""; rc=0
run() { # run [review-branch args...]
  rm -f "$STUB_DIR"/*
  out="$(cd "$repo" && "$review" "$@" 2>"$d/err")"; rc=$?
  err="$(<"$d/err")"
}
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1: ${2:-}"; fail=1; }

CC_REPLY=$'fine\nVERDICT: clean'; run
if (( rc != 0 )); then bad "command-code clean" "exit $rc: $err"
elif [[ "$out" != *"review: clean"* ]]; then bad "command-code clean" "stdout lacks 'review: clean': $out"
elif ! grep -q MARKER_LINE "$STUB_DIR/cc.prompt"; then bad "command-code clean" "review prompt lacks the diff"
elif ! grep -q "before it becomes a pull request" "$STUB_DIR/cc.prompt"; then bad "command-code clean" "review prompt lacks the branch sentence"
elif ! grep -q "Test scenarios" "$STUB_DIR/cc.prompt"; then bad "command-code clean" "review prompt does not ask for test scenarios"
elif ! grep -q "test: <" "$STUB_DIR/cc.prompt"; then bad "command-code clean" "review prompt does not ask which scenarios become repo tests"
elif [[ "$(<"$STUB_DIR/cc.args")" != *--effort* || "$(<"$STUB_DIR/cc.args")" != *high* ]]; then bad "command-code clean" "command-code ran without --effort high: $(<"$STUB_DIR/cc.args")"
elif [[ "$(<"$STUB_DIR/cc.args")" != *deepseek* ]]; then bad "command-code clean" "command-code ran without a deepseek model: $(<"$STUB_DIR/cc.args")"
elif [[ "$(<"$STUB_DIR/cc.args")" != *"--max-turns 50"* ]]; then bad "command-code clean" "command-code ran without a turn cap: $(<"$STUB_DIR/cc.args")"
else ok "command-code clean"; fi

export CC_REPLY=$'fine\nVERDICT: clean' GRUNT_MAX_TURNS=7; run; unset GRUNT_MAX_TURNS
if (( rc != 0 )); then bad "custom turn cap" "exit $rc: $err"
elif [[ "$(<"$STUB_DIR/cc.args")" != *"--max-turns 7"* ]]; then bad "custom turn cap" "args: $(<"$STUB_DIR/cc.args")"
else ok "custom turn cap"; fi

export CC_EXIT=8; run; unset CC_EXIT
if (( rc != 1 )); then bad "turn cap hit" "want exit 1, got $rc"
elif [[ "$err" != *"turn cap"* ]]; then bad "turn cap hit" "stderr: $err"
else ok "turn cap hit"; fi

export CC_HANG=1 GRUNT_TIMEOUT=1; run; unset CC_HANG GRUNT_TIMEOUT
if (( rc != 1 )); then bad "timeout" "want exit 1, got $rc"
elif [[ "$err" != *"timed out"* ]]; then bad "timeout" "stderr: $err"
else ok "timeout"; fi

CC_REPLY=$'a bug\nVERDICT: changes-needed'; run
if (( rc != 1 )); then bad "command-code changes-needed" "want exit 1, got $rc"; else ok "command-code changes-needed"; fi

CC_REPLY="no verdict here"; run
if (( rc != 1 )); then bad "no verdict" "want exit 1, got $rc"
elif [[ "$err" != *"no verdict line"* ]]; then bad "no verdict" "stderr: $err"
else ok "no verdict"; fi

CC_REPLY=""; run
if (( rc != 1 )); then bad "command-code failure" "want exit 1, got $rc"
elif [[ "$err" != *failed* ]]; then bad "command-code failure" "stderr: $err"
else ok "command-code failure"; fi

printf 'dirty\n' >>"$repo/file.txt"
CC_REPLY=$'fine\nVERDICT: clean'; run
if (( rc != 1 )); then bad "uncommitted tracked change" "exit $rc"
elif [[ "$err" != *uncommitted* ]]; then bad "uncommitted tracked change" "stderr: $err"
elif [[ -e "$STUB_DIR/cc.prompt" ]]; then bad "uncommitted tracked change" "command-code was called"
else ok "uncommitted tracked change"; fi
git -C "$repo" checkout -q -- .

git -C "$repo" checkout -q master
run
if (( rc != 1 )); then bad "no commits since base" "exit $rc"
elif [[ "$err" != *"no commits"* ]]; then bad "no commits since base" "stderr: $err"
else ok "no commits since base"; fi
git -C "$repo" checkout -q feature

run --base nope
if (( rc != 1 )); then bad "bad base" "exit $rc"
elif [[ "$err" != *"no such base"* ]]; then bad "bad base" "stderr: $err"
else ok "bad base"; fi

run --intent "fix the thing"
if (( rc != 0 )); then bad "intent in prompt" "exit $rc: $err"
elif ! grep -q "fix the thing" "$STUB_DIR/cc.prompt"; then bad "intent in prompt" "review prompt lacks the intent"
else ok "intent in prompt"; fi

rm -rf "$d"; exit $fail
