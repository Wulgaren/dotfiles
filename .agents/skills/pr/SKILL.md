---
name: pr
description: Push a branch or open a GitHub pull request. Use when the user says push, PR, or open a pull request. A PR from a fork targets the upstream repo and carries only this task's commits. VarioWeb uses varioweb-pr instead.
---

# Push and PR

The two words mean different things:

- **push**: push the current branch to its own remote (`git push`, or `git push -u origin <branch>` the first time). No rebase, no new branch, no PR. Done when the branch is on the remote.
- **PR**: the steps below. The user's local default branch often holds work the target has not taken, so a PR branch starts from the target's default branch and carries only the task's change.

## PR steps

1. **Find the target.** Run `gh repo view --json isFork,parent,defaultBranchRef,owner`.
   - Fork: the target is the parent repo and its default branch. Use the remote that points at the parent (usually `upstream`); add it as `upstream` if none does. The head is `<fork-owner>:<branch>`.
   - Not a fork: the target is `origin` and its default branch. The head is `<branch>`.
   Done when target repo, base branch and the remote that tracks it are named.

2. **Name the change.** List the files or commits that belong to this task: the uncommitted files you edited, or the commits on the task branch that are not on `<remote>/<base>`. Ask about anything else in the tree that might belong. Done when the list is named.

3. **Branch from the target.** `git fetch <remote>`, then `git switch -c <type>/<slug> <remote>/<base>`. Carry the change over:
   - Uncommitted work: `git diff -- <files> > /tmp/<slug>.patch`, `git stash`, switch, `git apply`, `git stash drop`.
   - Commits: `git cherry-pick <sha>...` (cherry-pick has no `-q` flag).
   Done when `git diff <remote>/<base> --stat` lists only the named files.

4. **Build and commit.** Run the repo's production build, or its usual gate when there is no build. Commit with a conventional message (`fix(scope): ...`). Done when the build passes and `git log <remote>/<base>..HEAD` shows only the task's commits.

5. **Push and open.** `git push -u origin <branch>`, then `gh pr create --repo <target> --base <base> --head <head>` with a body covering problem, cause, fix and testing, including what was not tested. `gh` can print noise on success, so confirm with `gh pr list --repo <target> --head <branch>`. Done when the PR URL is in hand.

6. **Remove the worktree.** Only if the PR branch was checked out in a worktree you created. From the main checkout, `git worktree remove <path>`. The branch keeps the commits, and the PR holds them on the remote. Done when `git worktree list` no longer shows the path. If git refuses because of uncommitted or untracked files, stop and list them; use `--force` only when the user asks.

7. **Restore the user's tree.** Switch back to the branch the user was on. If the change was uncommitted there, put it back uncommitted: `git cherry-pick -n <branch> && git restore --staged .`. Done when `git status` matches what it was before step 3.
