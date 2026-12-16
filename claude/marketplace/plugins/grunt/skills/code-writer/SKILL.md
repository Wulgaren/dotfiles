---
name: code-writer
description: Hand an implementation step to the grunt worker, which edits a git worktree while you write the spec and review the diff. Load before any step that changes more than 20 lines of code, including the fix that ends a debugging session.
---

# code-writer

You are the planner and reviewer. The worker writes the code. Each _step_ is a written _spec_ in, a committed diff out. Gate each step on its check. The review is gated (below), not automatic. The task lands in the user's working tree as uncommitted edits.

Script: `~/.claude/local-marketplace/plugins/grunt/scripts/code-write`. Run it from the main repository, as a standalone command. In Codex, set `sandbox_permissions: "require_escalated"` on each call and write the path out in full (`/Users/natios/.claude/local-marketplace/plugins/grunt/scripts/code-write` on this Mac): `~/.codex/rules/grunt.rules` approves only the full path, and a `~/` call goes to the approval reviewer.

## Delegate or write

Write the step yourself when it is diagnosis, a probe or a throwaway repro script; security, money or migration code; or a step whose spec would run about as long as the code, as in a small new project. Delegate the rest through the loop below. Done when you have picked one.

## Loop

1. **Plan.** Split the task into steps. Each step needs a spec the worker can follow alone and a check that proves it. Keep tightly coupled code in one task. Run tasks side by side only when they share no files and no interface you are still designing; parallel tasks on one app end in a hand merge across worktrees. Done when every step has a spec and a check command.

2. **Start.** `code-write start <task>` creates a worktree on branch `grunt/<task>` and prints its path. If the user's tree has uncommitted changes, the script stops. Ask the user whether the worker should build on those changes, then rerun with `--with-uncommitted` or `--from-head`. Done when the path is printed.

3. **Step.** `code-write step <task> --spec "<spec>" --check "<cmd>"`. The worker sees only the spec, so write it like a ticket for a capable stranger:
   - the files to change, and a neighbour file to mirror
   - the behaviour, with concrete inputs and outputs
   - the tests to write first when behaviour changes
   - what done looks like

   The check is the fastest command that proves the step, such as a focused test file or a typecheck. The worker loops on it, then the script runs it once more and prints the result, the worker's bullets, and the step diff.

   - Check passed: take the next step.
   - Check failed: `code-write step <task> --continue --spec "<notes>" --check "<cmd>"`, or fix it yourself with Edit on the worktree path. The next `step` or `finish` commits your fix. If the second try still fails, fix it yourself or `code-write abort <task>`.

   Done when every step's check has passed.

4. **Review.** When every step's check has passed, read the whole task diff against the plan and the repo's rules. Treat the worker's bullets as claims and the diff as truth.

   Each `step` already printed its own diff, so the task diff is usually complete in your context. Reopen a file in the worktree only when the diff leaves a question the diff cannot answer, and answer it in one call: `sed -n 'A,Bp'` over several ranges in a single Bash call costs one request, where one Read per file costs one each.

   **Run** `code-write review <task> --intent "<one sentence>"` (Command Code deepseek flash at high effort on the full series) only when any of these is true:
   - new or changed behaviour in logic, API, data, auth, money, or migrations
   - multi-file structural change (new module, shared helper, cross-layer wiring)
   - the check is weak relative to the risk (typecheck-only on a behaviour change, or no focused test where one belongs)
   - your own diff read finds a real risk and you want a second opinion

   **Skip** the review when all of these are true: checks passed; the diff is presentation, CSS, copy, config, or wiring (or a small self-fix after a prior pass); you personally read the full task diff and found nothing that needs another agent. Print `review: skipped (planner; <reason>)` and go to finish. `finish` does not require a prior `review: clean`.

   When you do run the review:
   - Findings are claims. Verify each against the code.
   - The reply ends with a **Test scenarios** section. Keep the one from the last review for step 6.
   - Small findings: fix them yourself in the worktree, re-read the delta, then **finish**. Do not re-run the review for planner self-fixes.
   - Larger findings: `code-write step <task> --continue --spec "<review notes>" --check "<cmd>"`, then review the series **once** more. Cap at one review round-trip per task unless a new high-severity risk appears after that continue.
   - The review runs on Command Code deepseek flash at high effort. A missing verdict is not clean; rerun the review once.

   On user stop or `code-write abort`, abort before starting another review. Abort kills an in-flight review for that task.

5. **Finish.** `code-write finish <task>` applies the whole task to the user's working tree, prints a diff stat, and deletes the worktree and branch. If the patch does not apply, the user's tree changed during the task. The worktree stays, so resolve it by hand.

6. **Exercise.** In the main tree, take the last review's Test scenarios; with the review skipped, write them yourself from the task diff, one line each: starting point, action, expected result. Add any behaviour the list missed. Write every `test:` scenario into the repo as a test beside the ones the file already holds, so it stays in the suite: each must fail with the change reverted, checked through the public interface the way the `tdd` skill describes. Run the `manual` scenarios through the real flow: the command, the page (the `playwright` skill for a web UI). A failing scenario is a bug: fix it and rerun that scenario. Done when every scenario passed, or you have told the user which ones you could not run and why. Then build and clean up as usual.

   **Friction**: when a scenario fights you (no way to drive it, missing data or access, a flaky run, a step you had to guess), tell the user what blocked it and propose the smallest change to this skill or the grunt scripts that would remove the block. Edit them only after the user agrees.

## Limits

- Worktrees live under `~/.cache/grunt/<repo>-<task>` (`$XDG_CACHE_HOME` is honored), inside the home directory rather than the system temp dir, so container builds that mount `$HOME` can see them.
- The worktree holds tracked files, any carried edits, and links to a root-level `node_modules`, `.venv` or `venv` (symlinks, or directory junctions on Windows). Other ignored files such as `.env` stay behind. When a check needs them, put the setup in the spec.
- The worker is a headless Command Code agent launched by `command-code` on `GRUNT_CODER_MODEL`, so it reads the project's CLAUDE.md and AGENTS.md but not your Claude Code hooks or plugins. `rm`, `del`, `git push`, `sudo` and the other commands in `GRUNT_DENY` come back to it as a refusal; it works around them and says so in its bullets. On macOS an OS sandbox fences its writes to the worktree, so a worker that ignores the spec cannot reach the user's files; `GRUNT_SANDBOX=0` turns that off. Windows has no OS fence, so the deny rules and your diff read are the boundary.
- `--continue` resumes the worker's session and resends the original spec under your notes, so a resumed worker sees the whole task. A session saved by a backend the plugin no longer uses is dropped with a note on stderr, and the step starts a fresh worker with that same resent spec.
- The linked root `node_modules` points npm workspace packages at the *main* checkout, so a fix to `packages/shared` in the worktree can pass the worker's unit tests while `vite build` still imports main's copy. Patch the shared package on main (or break the hoist), then rebuild. Finishing a task that only fixed the worktree copy conflicts if main already has the same change.
- Claude Code's Edit needs a Read of the exact path, and the main checkout and the worktree are different paths. After `code-write start`, read and edit through the worktree path, read each file at that path right before editing it, and pass absolute paths in every Bash call, since cwd resets between calls.
