#!/usr/bin/env bash
# Fixture test for web-search. Stubs command-code on PATH, so the search runs
# without a model. Checks the deepseek-only gate, argument handling, the
# server worker call, and the prompt. Exits 1 when any case fails.
# usage: web-search.test.sh [path-to-web-search]   (default: sibling web-search)
ws="${1:-$(dirname "$0")/web-search}"
ws="$(cd "$(dirname "$ws")" && pwd)/$(basename "$ws")"
d="$(mktemp -d)"; fail=0
bin="$d/bin"; stub="$d/stub"; mkdir -p "$bin" "$stub"
cat >"$bin/command-code" <<'EOF'
#!/usr/bin/env bash
cat >"$STUB_DIR/cc.prompt"
printf '%s\n' "$*" >"$STUB_DIR/cc.args"
jq -nc --arg t "${CC_REPLY:-}" '{type:"result",subtype:"success",finalText:$t,usage:{inputTokens:1,outputTokens:1}}'
EOF
chmod +x "$bin/command-code"
export PATH="$bin:$PATH" STUB_DIR="$stub" GRUNT_LOG="$d/grunt.log" TMPDIR="${TMPDIR:-/tmp}"
export CC_REPLY="cited findings"
unset GRUNT_SEARCH_MODEL GRUNT_EFFORT GRUNT_MODEL

out=""; err=""; rc=0
run() { # run [web-search args...]   (marker must already be exported)
  rm -f "$STUB_DIR"/*
  out="$(cd "$d" && "$ws" "$@" 2>"$d/err")"; rc=$?
  err="$(<"$d/err")"
}
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1: ${2:-}"; fail=1; }

# Native Claude (no launcher marker) must be refused, loudly, worker never run.
rm -f "$STUB_DIR"/*
out="$(cd "$d" && env -u GRUNT_DEEPSEEK "$ws" --query "anything 2026" 2>"$d/err")"; rc=$?
err="$(<"$d/err")"
if (( rc == 0 )); then bad "native claude refused" "exit 0"
elif [[ "$err" != *"deepseek"* || "$err" != *"native"* ]]; then bad "native claude refused" "stderr lacks deepseek/native guidance: $err"
elif [[ -e "$STUB_DIR/cc.args" ]]; then bad "native claude refused" "worker ran anyway"
else ok "native claude refused"; fi

export GRUNT_DEEPSEEK=1

run
if (( rc != 64 )); then bad "missing --query/--url" "want exit 64, got $rc"; else ok "missing --query/--url exits 64"; fi

run --query "command code web_search tool 2026"
if (( rc != 0 )); then bad "digest search" "exit $rc: $err"
elif [[ "$out" != *"cited findings"* ]]; then bad "digest search" "stdout lacks the reply"
elif [[ "$(<"$STUB_DIR/cc.args")" != *"--permission-mode dont-ask"* ]]; then bad "digest search" "worker not read-only: $(<"$STUB_DIR/cc.args")"
elif [[ "$(<"$STUB_DIR/cc.args")" == *"--yolo"* ]]; then bad "digest search" "worker ran with --yolo"
elif [[ "$(<"$STUB_DIR/cc.args")" != *"--effort high"* ]]; then bad "digest search" "worker not at high effort: $(<"$STUB_DIR/cc.args")"
elif ! grep -q "command code web_search tool 2026" "$STUB_DIR/cc.prompt"; then bad "digest search" "prompt lacks the query"
elif ! grep -q "web_fetch" "$STUB_DIR/cc.prompt"; then bad "digest search" "prompt lacks fetch-digest instruction"
else ok "digest search"; fi

run --query "x y 2026" --search-only
if (( rc != 0 )); then bad "search-only" "exit $rc: $err"
elif ! grep -q "Do not fetch" "$STUB_DIR/cc.prompt"; then bad "search-only" "prompt lacks do-not-fetch"
else ok "search-only"; fi

run --url "https://example.com/docs" --question "what does it say about limits?"
if (( rc != 0 )); then bad "fetch url" "exit $rc: $err"
elif ! grep -q "https://example.com/docs" "$STUB_DIR/cc.prompt"; then bad "fetch url" "prompt lacks the url"
elif ! grep -q "what does it say about limits?" "$STUB_DIR/cc.prompt"; then bad "fetch url" "prompt lacks the question"
else ok "fetch url"; fi

export GRUNT_SEARCH_MODEL="deepseek/test-search"
run --query "x y 2026"
if (( rc != 0 )); then bad "GRUNT_SEARCH_MODEL" "exit $rc: $err"
elif [[ "$(<"$STUB_DIR/cc.args")" != *"--model deepseek/test-search"* ]]; then bad "GRUNT_SEARCH_MODEL" "worker model wrong: $(<"$STUB_DIR/cc.args")"
else ok "GRUNT_SEARCH_MODEL"; fi
unset GRUNT_SEARCH_MODEL

rm -rf "$d"; exit $fail
