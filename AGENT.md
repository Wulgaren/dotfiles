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

3. **Tests first when behaviour changes.** Logic, APIs, validation, or transforms: load the `tdd` skill and follow it. Done when the skill's _Done when_ holds, or the change has nothing to test.

4. **_One path_.** Change the existing path. Remove the old helper, backdrop, global, or branch in the same change. Done when there is a single way to do the thing.

5. **_Instrument_ when the cause is unknown.** Add a log or probe, reproduce, read the output, then fix. Revert a speculative rewrite before the next guess. Done when the failing signal is visible, or the fix is the observed cause.

6. **Smallest diff.** Fix the root cause with the least new code. Extend an existing pattern before adding an abstraction. Done when nothing in the diff is optional for the target.

7. **_Exercise_ the path, then _build_.** Click or run the actual user flow (the widget, the command, the URL). Typecheck alone is not that step. Then run a production-style build when the repo has one (`npm run build`, `cargo build`, `go build`, and so on). `ts-check`, typecheck, lint, and unit tests alone do not satisfy this step when a production build exists. If none exists, run the repo's usual gate (typecheck, lint, test, hooks) and say there was no build script. Fix what you introduced. If the check was already red from unrelated files, say so and settle scope before expanding. Do not hand control back yet. A user-level `stop` hook will auto-continue you if you skip it after code edits. Done when the flow works and the build or gate passes, or you have reported pre-existing red and settled scope.

8. **_Cleanup_ before handoff.** When step 7 is green, follow the `cleanup` skill before handing control back. Skip only when this turn had no code edits. Done when cleanup finished (or correctly skipped) and control is handed back for the user to test.

## Preferences

- **Readable > clever.** Flat functions, explicit names, one obvious path.
- **Taste.** Before starting work, read the project's `.commandcode/taste/taste.md` (and any category files it references or other non-empty `taste.md` under `.commandcode/taste/`, plus `~/.commandcode/taste/` if present). They hold project-specific preferences and override general defaults.
- **Questions are read-only.** When the user asks what, why, or how something works, investigate and answer. Edit only when they ask for a change.
- **Real forks go to the question tool.** When a choice changes what gets built and guessing would waste the work, call `ask_user_question` instead of picking silently: two or three concrete options, the recommended one first, each saying what it costs. A question in prose buries the decision in the reply; the tool puts it in front of the user. Do not use it for a preference you can read off the code or the request.
- **Round trips.** Every tool call that waits on the one before it re-sends the whole conversation, so a call in a 300k-token session costs 300k tokens. Put the reads and checks you would run back to back into one Bash call: several `sed -n` ranges and `rg` patterns together, or build and test together. Cut output where it starts with `rg -m`, `tail`, or `head -c`.
- **Fresh sessions.** Long sessions spend most of the user's limit, and only the user can run `/clear`. When a phase is done and work continues in a new window, call the `handoff` skill with what the next session will focus on, then end the reply with the one command to paste: `/clear` when the session also holds earlier work unrelated to this task. Continuity lives in the handoff note; a fresh session loads it.
- **Close browser tabs.** Close every tab you open, and any other tab left playing media, once the task using it is done. Coming back to a topic after a gap, drop the tabs the next step no longer needs; keep one only if its state still matters. OpenBot's tabs survive restarts, and a forgotten video tab keeps decoding and drains the battery.
- **Comments.** Describe how a function, class, or type is used, above its definition. Skip line-by-line narration. When behavior changes, update or remove the comment in the same edit.
- **Packages.** Run every package command with bun: `bun install`, `bun add`, `bun run <script>`, `bunx` for npx, `bun test`. Agent shells don't load `.zshrc`, so the `npm`/`npx`/`node` aliases don't exist there; type the bun command itself. If a project's own tooling needs `package-lock.json` or `pnpm-lock.yaml`, ask before switching.
- **YAGNI.** Prefer the smallest model that makes the correct behavior unsurprising. When tempted to add abstractions, layers, or speculative machinery, follow the laziness and subtract-before-you-add skills.
- **Always-apply skills.** Load the skill with the `skill` tool, do not just recall the rule.
  - `unslop` on the final answer you hand the user: order it by the skill's _Final answers_ section, then one checklist pass, before your last message of the turn. Intermediate updates, progress notes and tool-adjacent prose skip it. Matching the surrounding style does not count, and a dense house style does not override it.
  - `cleanup` after code edits, before handoff.
  - `negative-space` when writing code that handles required data, network calls, file I/O, or parsing.
  - `code-writer` before any step that changes more than 20 lines of code, including the fix that ends a debugging session. The skill decides whether the worker writes it or you do.
  - The `principle-*` skills when debugging, under context pressure, refactoring, or sequencing an addition.

## Output

Output tokens cost more than input ones, and most of them go into tool arguments rather than prose.

- Reply in the fewest lines that answer, with no preamble and no restating of the request.
- Cite path:line. Keep file contents out of the reply.
- Edit the smallest region; Write only for a new file or a full replacement.
- Paste command output only for the lines that decide the next step.

# Agent learnings: struggles and resolutions

Workflow and tooling notes that transfer across projects. Add an entry here only when the struggle and fix would help in an unrelated repo; project-specific fixes and quirks go in that project's `AGENTS.md`.

## 1. First-class tools vs MCP / dynamic tools

**Struggle:** A skill names a first-class tool (`AskQuestion`, `Read`, `Grep`) and the agent hunts for it with `GetDynamicTools` / `CallDynamicTool` (often namespace `cursor`), then fails because the tool is already in the available tools list.

**Resolution:**
- Invoke first-class tools directly, same as `Read`.
- Use `GetDynamicTools` / `CallDynamicTool` only for tools that are *not* already listed as available.
- The `cursor` dynamic namespace is extra tools (`CreateGoal`, `GenerateImage`, `UpdateGoal`), not the main tool list.
- When writing a skill, say "call X the same way you call Read" rather than "harness built-in" or "MCP".

## 2. The shell is zsh, so unquoted variables don't split

**Struggle:** A bash-style loop like `for s in "a b" "c d"; do set -- $s; cmd "$1" "$2"; done` breaks. The shell tool runs zsh, which leaves `$s` whole, so `$1` gets `"a b"` and `$2` is empty. Subagents run in the same zsh and hit the same bug.

**Resolution:** Split explicitly with `${=s}` or a real array (`args=(a b); cmd "${args[@]}"`). For a longer bash script, run it with `bash -c '...'` or `bash script.sh`. When a loop looks wrong, call the command once with literal arguments to check.

---

# Driving a remote Windows box through rex

When the user says _Windows_ (on Windows, the Windows machine, pull it on Windows), they mean the host reached through `rex -S Windows`.

Every `rex -S HOST` call, `rex cp` included, needs a live session: `sid=$(rex -S HOST new --json | jq -r .session_id)`. Kill the sessions you opened when done: `rex -S HOST session kill "$sid"`. Always pass `--progress` to `rex cp`: the destination stays empty until the whole copy arrives, so without it a large copy looks frozen.

One command: run it and read its block.

```
b=$(rex -S HOST run -s "$sid" --keep-open --wait --json -- powershell -NoProfile -Command '...' | jq -r '.block_ids[0]')
rex -S HOST capture -b "$b"
```

Single-quote the PowerShell on the Mac side so local zsh leaves `$` alone; rex passes backslashes, `$`, braces and quoted spaces through intact.

Several steps: write them into one `.ps1` that logs its results, `rex cp script.ps1 HOST:C:/Users/<user>/`, run it with `--wait -- powershell -NoProfile -ExecutionPolicy Bypass -File C:/Users/<user>/script.ps1`, then `rex cp` the log back. A PowerShell 5 log arrives as UTF-16: `iconv -f UTF-16 -t UTF-8`. Done when the log shows the result and the script, log and your sessions are gone from the host.

Traps on the host:
- Paths: absolute and forward-slashed (`C:/Users/<user>/...`). `~` stays literal in arguments such as `git -C ~/x`.
- Long builds: `MSBuild ... *> log` buffers until exit. Wait in the script (`while (Get-Process MSBuild) { Start-Sleep 3 }`) and log a summary.
- Git Bash: `bash -l` hands off to the user's zsh, and there is no `setsid`.
- Interactive prompts (`[y/N]`, anything reading `/dev/tty`, such as `link.sh sync`) hang the run. Hand those commands to the user to run.
- File edits: copy out, edit, copy back, and match `shasum` against `Get-FileHash`. Check `git config core.autocrlf` before trusting line endings or byte sizes.
