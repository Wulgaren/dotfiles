#!/usr/bin/env bash
# Fixture test for review-branch. Builds a throwaway repo with a feature
# branch and stubs codex and command-code on PATH, so the reviewer chain runs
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
cat >"$bin/codex" <<'EOF'
#!/usr/bin/env bash
cat >"$STUB_DIR/codex.prompt"
out=""; prev=""
for a in "$@"; do
  [[ "$prev" == "--output-last-message" ]] && out="$a"
  prev="$a"
done
[[ -n "${CODEX_REPLY:-}" ]] && printf '%s' "$CODEX_REPLY" >"$out"
printf '{"type":"turn.completed","usage":{"input_tokens":1,"output_tokens":1}}\n'
exit "${CODEX_EXIT:-0}"
EOF
cat >"$bin/command-code" <<'EOF'
#!/usr/bin/env bash
cat >"$STUB_DIR/cc.prompt"
printf '%s\n' "$*" >"$STUB_DIR/cc.args"
jq -nc --arg t "${CC_REPLY:-}" '{type:"result",subtype:"success",finalText:$t,usage:{inputTokens:1,outputTokens:1}}'
EOF
chmod +x "$bin/codex" "$bin/command-code"
export PATH="$bin:$PATH" STUB_DIR="$stub" GRUNT_LOG="$d/grunt.log"
export CODEX_REPLY="" CC_REPLY="" CODEX_EXIT=0

out=""; err=""; rc=0
run() { # run [review-branch args...]
  rm -f "$STUB_DIR"/*
  out="$(cd "$repo" && "$review" "$@" 2>"$d/err")"; rc=$?
  err="$(<"$d/err")"
}
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1: ${2:-}"; fail=1; }

CODEX_REPLY=$'fine\nVERDICT: clean'; CC_REPLY=""; run
if (( rc != 0 )); then bad "codex clean" "exit $rc: $err"
elif [[ "$out" != *"review: clean"* ]]; then bad "codex clean" "stdout lacks 'review: clean': $out"
elif ! grep -q MARKER_LINE "$STUB_DIR/codex.prompt"; then bad "codex clean" "codex prompt lacks the diff"
elif ! grep -q "before it becomes a pull request" "$STUB_DIR/codex.prompt"; then bad "codex clean" "codex prompt lacks the branch sentence"
elif [[ -e "$STUB_DIR/cc.prompt" ]]; then bad "codex clean" "fallback ran on a clean verdict"
else ok "codex clean"; fi

CODEX_REPLY=$'a bug\nVERDICT: changes-needed'; CC_REPLY=""; run
if (( rc != 1 )); then bad "codex changes-needed" "want exit 1, got $rc"; else ok "codex changes-needed"; fi

CODEX_REPLY="no verdict here"; CC_REPLY=$'ok\nVERDICT: clean'; run
if (( rc != 0 )); then bad "fallback on no verdict" "exit $rc: $err"
elif [[ "$(<"$STUB_DIR/cc.args")" != *--effort* || "$(<"$STUB_DIR/cc.args")" != *high* ]]; then bad "fallback on no verdict" "command-code ran without --effort high: $(<"$STUB_DIR/cc.args")"
else ok "fallback on no verdict"; fi

CODEX_REPLY="boom"; CODEX_EXIT=1; CC_REPLY=$'ok\nVERDICT: clean'; run
if (( rc != 0 )); then bad "fallback on codex failure" "exit $rc: $err"; else ok "fallback on codex failure"; fi
CODEX_EXIT=0

printf 'dirty\n' >>"$repo/file.txt"
CODEX_REPLY=$'fine\nVERDICT: clean'; run
if (( rc != 1 )); then bad "uncommitted tracked change" "exit $rc"
elif [[ "$err" != *uncommitted* ]]; then bad "uncommitted tracked change" "stderr: $err"
elif [[ -e "$STUB_DIR/codex.prompt" ]]; then bad "uncommitted tracked change" "codex was called"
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
elif ! grep -q "fix the thing" "$STUB_DIR/codex.prompt"; then bad "intent in prompt" "codex prompt lacks the intent"
else ok "intent in prompt"; fi

rm -rf "$d"; exit $fail
