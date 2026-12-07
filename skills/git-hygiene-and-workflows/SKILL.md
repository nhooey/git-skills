---
name: git-hygiene-and-workflows
description: Load for git commits, staging, branch naming, .gitignore, SSH remotes, force-push, push mode, timeless files, or worktree tidying.
tags: [workflow, safety, style]
---

# Git hygiene and workflows

Local git rules, commit and branch conventions, push-mode selection, and branch or worktree tidying.

## Core non-obvious policies

- **Name paths and refs explicitly:** avoid sweeping commands (`git add -A`, `git commit -a`, `git reset --hard`, `git clean -f`, bare `git stash`, `git branch -D`, `git push --all`, `--no-verify`); prefer refusing variants (`git reset --keep`, `git branch -d`, `git clean -n`).
- **Force-push safely:** use `git push --force-with-lease --force-if-includes` (or `--force-with-lease=<branch>:<expected-sha>`), never plain `--force` or `-f`.
- **Commit format:** imperative subject under 72 chars (target ~50, no trailing period), blank line, unwrapped body (one sentence per line, no mid-sentence 72-column hard wrapping) explaining why not what, ≤4 paragraphs.
  Wrap file paths, CLI flags, commands, environment variables, and code identifiers in backticks (code references as plain `` `path:line` ``), and stamp agent assistance as an `Assisted-by: <harness>:<model>` trailer.
- **Branch names:** long, descriptive, dash-separated, autocomplete-friendly (3–6 words); no leading dates, bare tickets, or counter suffixes; name rename branches after the new name.
- **Timeless tracked files:** tracked files state current state only; rationale and history belong in commit messages (`CHANGELOG.md`, ADRs, and migration guides exempt).
- **`.gitignore` and remotes:** anchor single-location patterns with leading `/`; keep personal/editor droppings out of project `.gitignore` (use global excludes); prefer SSH remotes (`git@github.com:<owner>/<repo>.git`) over HTTPS.
- **Inspect and curate before pushing:** inspect `git status` and `git diff --cached` before committing; squash throwaway noise commits and amend forward (`git commit --fixup=<sha>` + `git rebase --autosquash <base>`) before pushing.
- **Push workflow mode:** read the saved mode from `.agents/skills/git-workflow-push-mode.preferences.md` (Mode 1 direct to main, Mode 2 PRs always, Mode 3 ask each time); probe with `scripts/detect-push-mode.sh` and ask once if unset.
- **Clean up worktrees and branches as you go:** remove linked worktrees (`git worktree remove`) and merged local branches (`git branch -d`) as soon as a PR merges or a disposable test/experiment task finishes; clear untracked build/cache artifacts, unlock locks you created before exiting, and archive unlanded, dirty, or `git cherry`-landed refs under `~/backups/` before removing.
- **Tidy branches and worktrees:** report first with `git-worktree-manager branches` (`scripts/tidy-branches.sh`) or `worktrees status` / `worktrees sweep`, apply only approved actions, and archive unlanded commits, stashes, or files under `~/backups/` before removal.

## Topic references

Load the relevant reference when working on that topic:

| Topic | Reference |
| --- | --- |
| Sweeping commands, refusing variants, CC Safety Net rulebooks | [references/avoid-sweeping-operations.md](references/avoid-sweeping-operations.md) |
| Branch naming and rename-branch conventions | [references/branch-naming.md](references/branch-naming.md) |
| Commit message format, drift modes, GFM shaping, Conventional Commits | [references/commit-messages.md](references/commit-messages.md) |
| Anchored `.gitignore`, global excludes, SSH remotes | [references/gitignore-and-remotes.md](references/gitignore-and-remotes.md) |
| Keeping history out of tracked files | [references/no-history-in-tracked-files.md](references/no-history-in-tracked-files.md) |
| Safe force-pushing and global `pre-push` hook forwarding | [references/push-force-safely.md](references/push-force-safely.md) |
| Inspecting staged diffs and curating unpushed history | [references/curate-and-inspect.md](references/curate-and-inspect.md) |
| Push workflow modes, detection probe, and question script | [references/push-mode.md](references/push-mode.md) |
| Clean-as-you-go worktree teardown, tidying branches/worktrees, and `~/backups/` archiving | [references/tidy-branches-and-worktrees.md](references/tidy-branches-and-worktrees.md) |

## Harness and tier companions

- Claude Code hooks, allow rules, pickers, and preferences loading: [harness/claude-code.md](harness/claude-code.md)
- Worked examples and step-by-step checklists for smaller models: [model-tiers/standard.md](model-tiers/standard.md)
