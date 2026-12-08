# Retire landed branches

Report from `git-worktree-manager status --format json`, retire landed branches with `git-worktree-manager sweep`, and leave branches that need judgment to a person.
Do not restate or hand-evaluate removal rules: run `git-worktree-manager rules` for the rule definitions and `git-worktree-manager status <branch>` for one branch's verdict.

## No rebasing during branch retirement

Retiring branches never rebases branches that are behind the default branch.
When an open branch behind the default branch needs the update, merge the default branch into it from its own worktree instead.

## Procedure

1. **Report:** run `git-worktree-manager status --format json` (or `git-worktree-manager sweep --dry-run`) to see every local branch and worktree with its verdict.
2. **Retire what is safe:** confirm the plan with the user when running interactively, then run `git-worktree-manager sweep`.
   `sweep` removes unlocked landed worktrees and deletes landed branches, content-landed branches (after archiving and verifying), and `preview/*` branches without worktrees.
3. **Report items needing human judgment:** list every kept branch with its state from `status` and what settles it:
   - **Stacked branches:** manage through the stacked-PR workflow (`github-pull-requests`, `references/stacked-pull-requests.md`), restacking each branch in its own worktree.
   - **Diverged local and remote copies:** inspect both tips before pushing or discarding; never force-push or delete without checking which side holds the intended commits.
   - **Upstream gone (unmerged):** the pull request was closed without merging or the remote branch was deleted on GitHub; ask whether to reopen a pull request or abandon it.
   - **Local-only branches older than a day:** open a pull request or abandon with `git-worktree-manager finish --abandon --reason <text>`.
   - **Branches checked out in a locked or dirty worktree:** follow [worktree-lifecycle.md](worktree-lifecycle.md) to release, finish, or ask the user.

If a permission layer refuses a delete, stop and give the user the exact command to run themselves.

## Archive guarantee

`git-worktree-manager` removes a branch without archiving only when its content is provably elsewhere (see `git-worktree-manager rules`).
For content-landed or abandoned branches, it archives to the local bare backup under `~/backups/git-archive/<owner>/<repo>.git` (`refs/archive/<branch>/<UTC time>`, never pushed to any remote), verifies the tip, object history, and connectivity, and keeps the branch if any check fails.
To archive an unlanded branch by hand before deleting it, use `git-worktree-manager archive write`; to recreate a deleted branch, run `git-worktree-manager recover <branch>`.
