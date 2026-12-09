#!/usr/bin/env bash
# Fixture test for playwright. Stubs codex and command-code on PATH, so the
# exerciser runs without a model. Checks the argument handling, the codex
# attempt, the prompt, and the fallback chain. Exits 1 when any case fails.
# usage: playwright.test.sh [path-to-playwright]   (default: the sibling playwright)
pw="${1:-$(dirname "$0")/playwright}"
# The cases run from inside the temp repo, so the path must be absolute.
pw="$(cd "$(dirname "$pw")" && pwd)/$(basename "$pw")"
d="$(mktemp -d)"; fail=0
repo="$d/repo"; mkdir -p "$repo" "$d/tmp"
bin="$d/bin"; stub="$d/stub"; mkdir -p "$bin" "$stub"
cat >"$bin/codex" <<'EOF'
#!/usr/bin/env bash
cat >"$STUB_DIR/codex.prompt"
printf '%s\n' "$*" >"$STUB_DIR/codex.args"
printf '%s\n' "$PWD" >"$STUB_DIR/codex.cwd"
out=""; prev=""
for a in "$@"; do
  [[ "$prev" == "--output-last-message" ]] && out="$a"
  prev="$a"
done
if [[ "${CODEX_EXIT:-0}" == 0 && -n "${CODEX_REPLY:-}" ]]; then
  printf '%s' "$CODEX_REPLY" >"$out"
  [[ -n "${CODEX_SHOT:-}" ]] && : >shot-01.png
fi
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
export PATH="$bin:$PATH" STUB_DIR="$stub" GRUNT_LOG="$d/grunt.log" TMPDIR="$d/tmp"
export GRUNT_SANDBOX=0 GRUNT_FALLBACK_MODEL="deepseek/test-fallback"
export CODEX_REPLY="" CC_REPLY="" CODEX_EXIT=0 CODEX_SHOT=""
unset GRUNT_UI_MODEL

out=""; err=""; rc=0
run() { # run [playwright args...]
  rm -f "$STUB_DIR"/*
  out="$(cd "$repo" && "$pw" "$@" 2>"$d/err")"; rc=$?
  err="$(<"$d/err")"
}
ok()  { echo "ok   $1"; }
bad() { echo "FAIL $1: ${2:-}"; fail=1; }

run --flow "open the settings dialog"
if (( rc != 64 )); then bad "missing --url" "want exit 64, got $rc"; else ok "missing --url exits 64"; fi

run --url "http://localhost:3000/app"
if (( rc != 64 )); then bad "missing --flow" "want exit 64, got $rc"; else ok "missing --flow exits 64"; fi

export CODEX_REPLY="looks fine" CODEX_SHOT=1
run --url "http://localhost:3000/app" --flow "open the settings dialog" --repo "$repo"
if (( rc != 0 )); then bad "codex success" "exit $rc: $err"
elif [[ "$out" != *"## exercise:"* ]]; then bad "codex success" "stdout lacks the header: $out"
elif [[ "$out" != *"looks fine"* ]]; then bad "codex success" "stdout lacks the reply"
elif [[ "$out" != *"screenshots:"* || "$out" != *"shot-01.png"* ]]; then bad "codex success" "stdout lacks the screenshots: $out"
elif [[ "$(<"$STUB_DIR/codex.args")" != *"-m gpt-6.2-sol"* ]]; then bad "codex success" "codex args lack -m gpt-6.2-sol: $(<"$STUB_DIR/codex.args")"
elif [[ "$(<"$STUB_DIR/codex.args")" != *workspace-write* ]]; then bad "codex success" "codex args lack workspace-write"
elif [[ "$(<"$STUB_DIR/codex.args")" != *sandbox_workspace_write.network_access=true* ]]; then bad "codex success" "codex args lack network access"
elif [[ "$(<"$STUB_DIR/codex.cwd")" == "$repo" ]]; then bad "codex success" "codex ran in the repo"
elif ! grep -q "http://localhost:3000/app" "$STUB_DIR/codex.prompt"; then bad "codex success" "prompt lacks the url"
elif ! grep -q "open the settings dialog" "$STUB_DIR/codex.prompt"; then bad "codex success" "prompt lacks the flow"
elif ! grep -q "$repo" "$STUB_DIR/codex.prompt"; then bad "codex success" "prompt lacks the repo path"
else ok "codex success"; fi

export CODEX_SHOT=""
export GRUNT_UI_MODEL=gpt-test
export CODEX_REPLY="looks fine"
run --url "http://localhost:3000/app" --flow "open the settings dialog" --repo "$repo"
if (( rc != 0 )); then bad "GRUNT_UI_MODEL" "exit $rc: $err"
elif [[ "$(<"$STUB_DIR/codex.args")" != *"-m gpt-test"* ]]; then bad "GRUNT_UI_MODEL" "codex args lack -m gpt-test: $(<"$STUB_DIR/codex.args")"
else ok "GRUNT_UI_MODEL=gpt-test"; fi
unset GRUNT_UI_MODEL

export CODEX_REPLY="" CODEX_EXIT=1 CC_REPLY="fallback report"
run --url "http://localhost:3000/app" --flow "open the settings dialog" --repo "$repo"
if (( rc != 0 )); then bad "codex failure falls back" "exit $rc: $err"
elif [[ ! -e "$STUB_DIR/cc.args" ]]; then bad "codex failure falls back" "command-code never ran"
elif [[ "$(<"$STUB_DIR/cc.args")" != *--yolo* ]]; then bad "codex failure falls back" "command-code ran without --yolo: $(<"$STUB_DIR/cc.args")"
elif [[ "$(<"$STUB_DIR/cc.args")" != *--effort* || "$(<"$STUB_DIR/cc.args")" != *high* ]]; then bad "codex failure falls back" "command-code ran without --effort high: $(<"$STUB_DIR/cc.args")"
elif [[ "$out$err" != *"deepseek/test-fallback"* ]]; then bad "codex failure falls back" "output lacks the fallback model: $out$err"
else ok "codex failure falls back"; fi

export CODEX_REPLY="" CODEX_EXIT=0 CC_REPLY="fallback report"
run --url "http://localhost:3000/app" --flow "open the settings dialog" --repo "$repo"
if (( rc != 0 )); then bad "codex empty reply falls back" "exit $rc: $err"
elif [[ ! -e "$STUB_DIR/cc.args" ]]; then bad "codex empty reply falls back" "command-code never ran"
else ok "codex empty reply falls back"; fi

rm -rf "$d"; exit $fail
