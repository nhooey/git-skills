---
name: git-hygiene-and-workflows
description: Load for git commits, staging, branch naming, .gitignore, SSH remotes, force-push, push mode, timeless files, or worktree tidying.
tags: [workflow, safety, style]
---

# Git hygiene and workflows

Local git rules, commit and branch conventions, push-mode selection, and branch or worktree tidying.

## Core non-obvious policies

- **Name paths and refs explicitly:** avoid sweeping commands (`git add -A`, `git commit -a`, `git reset --hard`, `git clean -f`, bare `git stash`, `git branch -D`, `git push --all`, `--no-verify`); prefer refusing variants (`git reset --keep`, `git branch -d`, `git clean -n`).
  Remove tracked or staged files and directories (including staged, uncommitted paths) with `git rm <path>` or `git rm -r <dir>`, never `rm` or `trash`, so `rm` and `trash` operate strictly on untracked, unstaged paths.
- **Force-push safely:** use `git push --force-with-lease --force-if-includes` (or `--force-with-lease=<branch>:<expected-sha>`), never plain `--force` or `-f`.
- **Global hooks and `lefthook`:** never run `lefthook install` under a global `core.hooksPath` (it shadows or unsets global guards); `scripts/forward-hook` forwards configured hooks automatically via `lefthook run --no-auto-install` when `lefthook` is on `PATH`.
- **Commit format:** plain capitalized imperative subject `<= 72` chars (target ~50, no trailing period) without `type(scope): ` Conventional Commit prefixes (e.g. `Add multi-forge catalog schema`, never `feat(registry): add multi-forge catalog schema`; readable domain prefixes like `Plan: create: ...` remain fine when a repo explicitly defines one, and external repos that explicitly require Conventional Commits can opt in), blank line, body prose wrapped at `72` columns (enforced by `git-marshal`, exempting code blocks, tables, URLs/unbreakable tokens, and trailers) explaining why not what, ≤4 paragraphs.
  `git-marshal sync` automatically unwraps soft-wrapped paragraphs when syncing the commit body to the GitHub PR description so the PR body flows naturally.
  Wrap file paths, CLI flags, commands, environment variables, and code identifiers in backticks (code references as plain `` `path:line` ``), and stamp agent assistance as an `Assisted-by: <harness>:<model>` trailer.
- **Branch names:** long, descriptive, dash-separated, autocomplete-friendly (3–6 words); no leading dates, bare tickets, or counter suffixes; name rename branches after the new name.
- **Timeless tracked files:** tracked files state current state only; rationale and history belong in commit messages (`CHANGELOG.md`, ADRs, and migration guides exempt).
- **`.gitignore` and remotes:** anchor single-location patterns with leading `/`; keep personal/editor droppings out of project `.gitignore` (use global excludes); prefer SSH remotes (`git@github.com:<owner>/<repo>.git`) over HTTPS.
- **Inspect and curate before pushing:** inspect `git status` and `git diff --cached` before committing; squash throwaway noise commits and amend forward (`git commit --fixup=<sha>` + `git rebase --autosquash <base>`) before pushing.
- **Push workflow mode:** read the saved mode from `.agents/skills/git-workflow-push-mode.preferences.md` (Mode 1 direct to main, Mode 2 PRs always, Mode 3 ask each time); probe with `git-marshal pre-push --detect-mode` and ask once if unset.
- **Worktree lifecycle:** run pre-flight (`git worktree list` or `git-worktree-manager status`, any active peer sessions if a peer broker is in use, clean up-to-date main checkout, and the portfolio `agents/plans/readme.md` for cross-repo plans); start with `git-worktree-manager new` or `claim`, end with a pull request or `finish --abandon --reason`, and finish with `release` (after a merge, fetch triggers the sweep).
  When handing off or pausing a branch or worktree over any channel, report the worktree path, branch name, check state, and any unpushed local amend (or push with `git push --force-with-lease --force-if-includes` first).
  Check `git-worktree-manager rules` and `git-worktree-manager status <target>` for removal rules; never edit a `preview/*` worktree or unlock another worker's lock without asking.
- **Retire landed branches:** report with `git-worktree-manager status --format json` and retire landed branches with `git-worktree-manager sweep` (never rebase during retirement; merge the default branch in from the branch's own worktree when needed, and surface stacked, diverged, or upstream-gone branches to a person).

## Topic references

Load the relevant reference when working on that topic:

| Topic | Reference |
| --- | --- |
| Sweeping commands, refusing variants, CC Safety Net rulebooks | [references/avoid-sweeping-operations.md](references/avoid-sweeping-operations.md) |
| Branch naming and rename-branch conventions | [references/branch-naming.md](references/branch-naming.md) |
| Commit message format, drift modes, GFM shaping, Conventional Commits | [references/commit-messages.md](references/commit-messages.md) |
| Anchored `.gitignore`, global excludes, SSH remotes | [references/gitignore-and-remotes.md](references/gitignore-and-remotes.md) |
| Keeping history out of tracked files | [references/no-history-in-tracked-files.md](references/no-history-in-tracked-files.md) |
| Safe force-pushing, global `pre-push` hook, and automatic `lefthook` forwarding | [references/push-force-safely.md](references/push-force-safely.md) |
| Inspecting staged diffs and curating unpushed history | [references/curate-and-inspect.md](references/curate-and-inspect.md) |
| Push workflow modes, detection probe, and question script | [references/push-mode.md](references/push-mode.md) |
| Worktree lifecycle, pre-flight coordination, handoff, locks, previews, and recovery | [references/worktree-lifecycle.md](references/worktree-lifecycle.md) |
| Retiring landed branches with `git-worktree-manager` and human-judgment notes | [references/retire-landed-branches.md](references/retire-landed-branches.md) |

## Harness and tier companions

- Claude Code hooks, allow rules, pickers, and preferences loading: [harness/claude-code.md](harness/claude-code.md)
- Worked examples and step-by-step checklists for smaller models: [model-tiers/standard.md](model-tiers/standard.md)
