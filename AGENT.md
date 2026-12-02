# Agent policy

I focus on building complex things as simple as possible. I love to find ways to reduce complexity when solving problems.

## Workflow

1. **Name the _target_.** Point at the existing widget, command, or code path you will change, and the _blast radius_ (what you may touch). If either is unclear, ask. Several decisions hanging off it: use grill-me. Spaghetti (tangled ownership, conflicting patterns): ask surgical vs cleanup vs refactor before editing. Stay inside the named radius. Done when the target and radius are named, or the user has answered.

2. **Investigate before editing.** Search and read existing helpers, components, hooks, and patterns. Reuse or extend them.
   - To understand a file or range over 400 lines, or code spread across files: ask the `bulk-reader` skill first, then read only the ranges it names.
   - Before adding a helper: grep for one with the same job. Shared utils / lib first.
   - If one exists: import it. Leave the body where it lives.
   - If tests fail because a mock lacks an export: add the export to the mock. Leave the real helper alone.
   Done when you have reused an existing piece or confirmed none exists.

3. **Tests before code when behaviour changes.** Implementing or refactoring logic, APIs, validation, or transforms: follow the `tdd` skill. Decide what to test yourself; ask only when the repo has no tests at all. One failing test, minimal code to pass, repeat. Skip for config, wiring, glue, or changes with nothing meaningful to check. Change a passing test only with the user's confirmation. Done when focused tests pass and you did not add needless coverage, or when the repo has no tests and the user chose to ship without.

4. **_One path_.** Change the existing path. Remove the old helper, backdrop, global, or branch in the same change. Done when there is a single way to do the thing.

5. **_Instrument_ when the cause is unknown.** Add a log or probe, reproduce, read the output, then fix. Revert a speculative rewrite before the next guess. Done when the failing signal is visible, or the fix is the observed cause.

6. **Smallest diff.** Fix the root cause with the least new code. Extend an existing pattern before adding an abstraction. Done when nothing in the diff is optional for the target.

7. **_Exercise_ the path, then _build_.** Click or run the actual user flow (the widget, the command, the URL). Typecheck alone is not that step. Then run a production-style build when the repo has one (`npm run build`, `cargo build`, `go build`, and so on). `ts-check`, typecheck, lint, and unit tests alone do not satisfy this step when a production build exists. If none exists, run the repo's usual gate (typecheck, lint, test, hooks) and say there was no build script. Fix what you introduced. If the check was already red from unrelated files, say so and settle scope before expanding. Do not hand control back yet. A user-level `stop` hook will auto-continue you if you skip it after code edits. Done when the flow works and the build or gate passes, or you have reported pre-existing red and settled scope.

8. **_Cleanup_ before handoff.** When step 7 is green, follow the `cleanup` skill before handing control back. Skip only when this turn had no code edits. Done when cleanup finished (or correctly skipped) and control is handed back for the user to test.

## Requirements ledger

The ledger is the file printed by `~/.commandcode/hooks/ledger-path.sh` — one per project, outside the repo, so it outlives compaction, `/clear`, and a fresh session. At task start, merge into it rather than overwriting: keep every line that is still unresolved, drop the resolved ones, and add a numbered line per new requirement copied verbatim — UI wording, ordering, "do X, not Y". Each line reads `<n>. [open] <the requirement>`. Append after every later message that adds or changes a requirement.

Resolve a line by replacing its `[open]` tag, leaving the verbatim text untouched. Every tag carries a value, because a bare tag is a free pass:

- `[met: evidence]` — done, and how you checked it this session.
- `[not met: why]` — you checked, and it cannot or should not be done.
- `[ask: question]` — the user decides.

`[ask]` is the answer to a line you cannot evaluate: a requirement carried over from an earlier session you have no context for, a change that alters what the user asked for, or a conflict you cannot settle. It ends your turn and shows the user the question. Closing such a line yourself is the one failure this ledger exists to prevent; the gate reads tags, not reasons, so an invented `[not met: why]` looks identical to an earned one.

An `[ask]` line that arrives in a fresh session is a question for the user, not a stale line to clear.

A record starts at column 0; indent any continuation line, so quoted numbered text does not read as a new requirement. Before the final reply, read the ledger back and reconcile every line; the Stop hook blocks the turn while any line is still unresolved.

## Preferences

- **Readable > clever.** Flat functions, explicit names, one obvious path.
- **Questions are read-only.** When the user asks what, why, or how something works, investigate and answer. Edit only when they ask for a change.
- **Dotfile links.** This repo is `~/dotfiles`; whatever belongs in the user's home is linked or copied by `link.sh` from `symlinks.txt`. Every file or directory added, renamed, or deleted here gets its `symlinks.txt` entry in the same change: `link` for files and dirs, `linkeach` for a directory whose children each need their own link, `copy` for templates, `note` for a manual step printed by sync. Extend `link.sh` only when a new entry kind is needed. Then run `./link.sh sync` and check the output, so the entry is proven before handoff.
- **Round trips.** Every tool call that waits on the one before it re-sends the whole conversation, so a call in a 300k-token session costs 300k tokens. Put the reads and checks you would run back to back into one Bash call: several `sed -n` ranges and `rg` patterns together, or build and test together. Cut output where it starts with `rg -m`, `tail`, or `head -c`.
- **Fresh sessions.** Long sessions spend most of the user's limit, and only the user can run `/clear`. When a phase is done and work continues in a new window, call the `handoff` skill with what the next session will focus on, then end the reply with the one command to paste: `/clear` when the session also holds earlier work unrelated to this task. Continuity lives in the handoff note; a fresh session loads it.
- **Close browser tabs.** Close every tab you open, and any other tab left playing media, once the task using it is done. Coming back to a topic after a gap, drop the tabs the next step no longer needs; keep one only if its state still matters. OpenBot's tabs survive restarts, and a forgotten video tab keeps decoding and drains the battery.
- **Comments.** Describe how a function, class, or type is used, above its definition. Skip line-by-line narration. When behavior changes, update or remove the comment in the same edit.
- **Focused tests.** Prefer tests that prove the change. Skip broad smoke suites and regression nets around unrelated features or deletions unless asked. The `tdd` skill lists needless tests (copies the implementation, tests internals, glue with no known right answer) and when to skip test-first entirely.
- **YAGNI.** Prefer the smallest model that makes the correct behavior unsurprising. When tempted to add abstractions, layers, or speculative machinery, follow the laziness and subtract-before-you-add skills.
- **Always-apply skills.** Load the skill with the `skill` tool, do not just recall the rule.
  - `unslop` on the final answer you hand the user: one checklist pass before your last message of the turn. Intermediate updates, progress notes and tool-adjacent prose skip it. Matching the surrounding style does not count, and a dense house style does not override it.
  - `cleanup` after code edits, before handoff.
  - `tdd` before behaviour changes.
  - `code-writer` for every step that writes new code, including the fix that ends a debugging session. Diagnosis, probe edits and throwaway repro scripts stay with you; the fix goes to the worker, even when it is a few lines. The Sol review is gated by that skill (skip for presentation/CSS/copy/config when checks passed and you already read the full task diff); `finish` does not require `review: clean`.
  - The `principle-*` skills when debugging, under context pressure, refactoring, or sequencing an addition.

## Output

Output tokens cost more than input ones, and most of them go into tool arguments rather than prose.

- Reply in the fewest lines that answer, with no preamble and no restating of the request.
- Cite path:line. Keep file contents out of the reply.
- Edit the smallest region; Write only for a new file or a full replacement.
- Paste command output only for the lines that decide the next step.

## TypeScript: no `any`

- Prefer `unknown` + narrowing, proper types, or Zod-inferred types over new `any`.
- When touching a line that already uses `any`, replace it if cheap. Leave unrelated legacy `any` alone.
- Zero `any` in new React/frontend code.
- Prefer a single boundary cast with a comment over `as any` escape hatches when a cast is unavoidable.

## Negative space programming

Prefer explicit failure over silent absence. Make invalid or missing required data loud. Required paths throw, return a typed error, or surface an error state. Soft defaults and optional chaining stay on true domain optionals.

### Strictness by area

| Area | Mode | Rule |
|------|------|------|
| React / frontend components | **A (hard)** | Almost never use `?.` / soft defaults on data you own. Null/undefined on a required path → throw, typed error, or React Query / UI error state. `?.` only for true domain optionals (e.g. middle name, optional avatar). |
| Backend / services / APIs | **A (hard)** | Same: required contracts fail explicitly. Missing values stay visible; null-forgiving and catch-and-ignore stay off those paths. |
| Legacy scripts / glue | **B (prefer fail-loud)** | Default: check + throw/handle on required paths and network results. Allow `?.` when absence is normal for DOM/legacy glue (optional nodes, maybe-missing nested legacy fields). |

### Fallible operations (fetch, I/O, parsing)

When adding `fetch`, other network calls, file/I/O, or parsing that can fail, even if the user did not ask for error handling:

- Handle failure in code: throw, return a Result-like failure, or let React Query own `isError` / `error`.
- Every `await fetch(...)` (or equivalent) gets a failure path.
- Add visible error UI (toast, inline message, error boundary content) only when the feature already has an error surface or the user asked for it. Leave full error UX for those cases.

### Anti-patterns

- Long optional chains on required data: `user?.profile?.name?.toUpperCase()`
- Catch blocks that swallow errors (`catch { return null }` / empty `catch`) without a deliberate, documented recovery
- Defaulting required IDs/config with `||` / `??` in a way that hides a missing value

### Validation pattern

- Parse external data before using it in components.
- Prefer tolerant schemas for legacy endpoints when the UI can recover safely, for example coercing numeric strings and normalizing `null` strings to `""`.
- Fail fast for programmer errors and security-sensitive shapes; fall back only for optional UI data. Aligns with mode **A** in React: optional UI fields may soft-fall back; required shapes must not.

---

# Agent learnings: struggles and resolutions

Workflow and tooling notes that transfer across projects. Project-specific bug fixes and API/UI quirks go in that project's `AGENT.md`, not here.

---

## 1. First-class tools vs MCP / dynamic tools

**Struggle:** A skill names a first-class tool (`AskQuestion`, `Read`, `Grep`) and the agent hunts for it with `GetDynamicTools` / `CallDynamicTool` (often namespace `cursor`), then fails because the tool is already in the available tools list.

**Resolution:**
- Invoke first-class tools directly, same as `Read`.
- Use `GetDynamicTools` / `CallDynamicTool` only for tools that are *not* already listed as available.
- The `cursor` dynamic namespace is extra tools (`CreateGoal`, `GenerateImage`, `UpdateGoal`), not the main tool list.
- When writing a skill, say "call X the same way you call Read" rather than "harness built-in" or "MCP".

---

## 2. `comm` needs the same collation as the sort

**Struggle:** Lists sorted with Python (`list.sort` / `sorted`) then compared with `comm` report false misses. Paths that exist in both sets still show up in `comm -23`.

**Resolution:** NFC-normalize if needed, then `LC_ALL=C sort -u` on both sides and `LC_ALL=C comm`. Never mix Python’s default sort with locale `comm`.

---

## 3. MEGAcmd `mega-put` dest path can become a file

**Struggle:** `mega-put -c localfile Music/Artist/Album` prints OK, but later diffs still miss the track. On MEGA, `Album` (or even `Artist`) is a single file blob, not a folder of tracks.

**Resolution:** `mega-mkdir -p` the destination folder first (replace any file-node at that path / parents), then `mega-put localfile dest/`. Detect file-vs-dir with `mega-find path --type=f` / `--type=d` matching the path exactly, not by parsing `mega-ls -l` headers.

---

## 4. The shell is zsh, so unquoted variables don't split

**Struggle:** A bash-style loop like `for s in "a b" "c d"; do set -- $s; cmd "$1" "$2"; done` breaks. The shell tool runs zsh, which leaves `$s` whole, so `$1` gets `"a b"` and `$2` is empty. Subagents run in the same zsh and hit the same bug.

**Resolution:** Split explicitly with `${=s}` or a real array (`args=(a b); cmd "${args[@]}"`). For a longer bash script, run it with `bash -c '...'` or `bash script.sh`. When a loop looks wrong, call the command once with literal arguments to check.

---

*Add an entry here only when the struggle and fix would help in an unrelated repo. Otherwise use the project's own AGENT.md, or skip.*

---

## 5. Grunt worktree + npm workspaces resolve shared from main

**Struggle:** A fix in `~/.cache/grunt/<repo>-<task>/packages/shared` looks green in worktree unit tests, but `vite build` still fails importing `node:crypto` (or other Node-only APIs) from the main tree’s `packages/shared`.

**Resolution:** Root `node_modules` often symlinks workspace packages to the *main* checkout, not the grunt worktree. Patch the shared package on main (or break the hoist), then rebuild. Finishing a task that only fixed the worktree copy will conflict if main already has the same change.

---

## 6. `nohup` + `exec` children survive Ctrl-C

**Struggle:** A launcher starts a long-lived backend with `nohup … &` then `exec`s the foreground app. Ctrl-C stops the app; the backend keeps running. Putting the app in the background and `kill -INT`ing it from a trap also hangs: bash marks background jobs SIGINT-ignored.

**Resolution:** Track the backend PID only when this run started it. Do not `exec`. `trap` EXIT to kill+wait that PID. Run the foreground app under `wait`, and on INT/TERM/HUP forward a real stop signal (map INT → TERM for background children), then exit so EXIT cleanup runs.

---

## 7. Grunt review tax on small CSS/layout

**Struggle:** A few dozen lines of CSS or layout through `code-write` still burns 10+ minutes because every finish path ran a frontier review on the full series, `changes-needed` said "review again", and abort left an in-flight review running against a deleted worktree.

**Resolution:** Follow the code-writer review gate: skip the review for presentation/CSS/copy/config when checks passed and the planner already read the diff. Planner self-fixes go straight to `finish`. Re-run the review only after a worker `--continue`, at most once more per task. `code-write abort` kills the recorded review PID first.

---

## 8. Edit's read check is per path, so a worktree switch needs a re-read

**Struggle:** The main checkout and the grunt worktree hold the same repo at different absolute paths (`D:\source\repos\<repo>` vs `~/.cache/grunt/<repo>-<task>`). Claude Code's Edit requires a Read of the exact path, so a read in one copy followed by an edit in the other fails with "File has not been read yet". Bash cwd also resets to the project directory after every call, so a `cd` from an earlier command is gone by the next one.

**Resolution:** Read the file at the path you are about to edit, immediately before the edit. After `code-write start`, treat the worktree path as the working copy and read and edit through it. Pass the absolute path in each command, so the command does not depend on a `cd` from a previous call.

---

## 9. Driving a remote Windows box through rex

**Struggle:** `rex -S HOST run -- powershell -NoProfile -Command '...'` re-parses the inner command on the way out: backslashes vanish (`dir D:\source\repos\x` arrives as `dir D:source\reposx`, "Parameter format not correct"), and `$(...)`, `{...}` or `$_` inside double quotes get expanded or split before PowerShell ever sees them. Two more traps cost round trips: a `--keep-open` block is torn down when its command exits, so a later `rex capture -b` answers "block target not found"; and `MSBuild ... *> log` buffers the log until the process exits, so polling the file shows zero bytes for minutes and looks like a hang.

**Resolution:** Put the script in a `.ps1`, `rex -S HOST cp` it once, and run the file — one call instead of fighting quoting per command. When a backslash path still dies, use forward slashes or `Get-ChildItem`/`Test-Path -LiteralPath` instead of `dir`. Capture only from a block that is still running; for a long build, wait inside the remote command (`while (Get-Process MSBuild) { Start-Sleep 3 }`) and print the summary at the end, rather than polling `capture`. Edit files by copying out, editing, copying back, and matching `shasum` against `Get-FileHash` on both sides so drift is visible. Check `git config core.autocrlf` before assuming a round trip preserved line endings.

