---
name: playwright
description: Offload browser exercising of a running web app to the grunt worker, which clicks through one flow with Playwright and returns findings plus screenshot paths. Use after a UI change, once the URL is serving.
---

# playwright

Hands one flow in a running web app to the grunt exerciser. Sol runs it through `codex`; when Sol fails, the `deepseek` fallback runs the same prompt at high effort. The worker runs in a temp scratch directory and never edits the repo.

## Workflow

1. **Serve first.** Start the app and make sure the URL answers before calling. The exerciser cannot bring the app up.

2. **Run one flow.**

   ```
   ~/.claude/local-marketplace/plugins/grunt/scripts/playwright --url http://localhost:3000/app --flow "open settings and save"
   ```

   Add `--repo <dir>` when the code is not in the current directory, `--steps "<list>"` for an ordered path, and `--playwright <dir>` for a non-standard install.

3. **Check the claims.** The report is what the worker says it saw. Open the screenshot paths yourself when a finding is visual.

## Limits

- The worker never edits the repo, so fixes stay with the planner.
- The `deepseek` fallback is text-only: it may report without looking at the images.
