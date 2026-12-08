# Push workflow mode

Each repository uses one push workflow mode, chosen once by the user, saved in the project's tracked preferences file, and applied silently on later pushes.

## Detection probe

Run `scripts/detect-push-mode.sh` to inspect the repository before asking:

```bash
bash scripts/detect-push-mode.sh
# branch=<current>|DETACHED
# pr_history=yes|no|unknown
# open_pr=<number>|none|unknown
# recommended_mode=1|2
```

When `GH_TOKEN` and `GITHUB_TOKEN` are unset, the probe invokes `gh` through `git-marshal auth exec` (honoring `SECRETSPEC_REASON`) so SecretSpec auth applies automatically.
When `gh` is unavailable or fails, the probe reports `unknown` and recommends Mode 2.

## The three modes

- **Mode 1 — Direct to main:** the repo has no PR history; push straight to main.
  On a feature branch, push the branch only (never merge or open a PR) unless the saved Q2 answer says otherwise.
- **Mode 2 — PRs always:** never push directly to main.
  On main with new commits, stop and ask (move commits to a feature branch, reset main to remote tip, push branch, open PR).
  On a feature branch, push the branch and follow the saved Q3 answer; open or re-sync PRs via `git-marshal sync` on `PATH`, never `gh pr create`.
  Once the PR is open, stop; the user merges their own PRs.
- **Mode 3 — Ask each time:** probe `gh pr list --head <branch> --state open` and ask before pushing.

Always stop and ask in anomalous states (on main in Mode 2, detached HEAD, mid-rebase).

## Question script

Use fixed literal prefixes so prompts stay deterministic across sessions (only bracketed segments vary):

### Q1: primary mode

> Which Git push workflow do you want to use for this repo? (recommended: `[Mode N]`)
>
> - **Mode 1 — Direct to main:** This repo has never had a PR opened; just push commits straight to the main branch.
> - **Mode 2 — PRs always:** Never push directly to main. Always go through a feature branch + pull request.
> - **Mode 3 — Ask each time:** Prompt before every push.

### Q2: on a feature branch in Mode 1

> In Mode 1 (no PRs ever opened — just push to main), what should happen when you're on feature branch `[branch-name]` with new commits and ask Claude to push?
>
> - **Push the branch only:** Push the current branch to its remote without touching main.
> - **Fast-forward main, push main:** Fast-forward main locally, push main, delete the feature branch; ask if FF is impossible.
> - **Merge into main, push main:** Switch to main, merge the feature branch, push main, delete the feature branch.
> - **Ask in this case:** Ask each time when on a feature branch.

### Q3: on a feature branch in Mode 2

> In Mode 2 (PRs always — never push to main), what should happen when you're on feature branch `[branch-name]` and ask Claude to push?
>
> - **Push branch + open PR:** Push the branch and open a PR with `git-marshal sync` if none exists (or re-sync after amend).
> - **Push branch only:** Push the branch and leave opening a PR to the user.
> - **Ask whether to open PR:** Push the branch, then ask whether to open a PR.

## Preferences file

Save the answer in `.agents/skills/git-workflow-push-mode.preferences.md` (tracked in git so every worktree and agent reads it; in Mode 2 commit it via a PR):

```markdown
- Mode: 2 (PRs always, never push to the default branch)
- On a feature branch: Push branch + open PR
```

A one-off request contradicting the saved mode is a one-off override, not a mode change; update the file first when the user asks to switch modes.
