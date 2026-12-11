# Worktree lifecycle

`git-worktree-manager` owns every mechanical removal and archiving rule.
Run `git-worktree-manager rules` for the rule definitions and `git-worktree-manager status <worktree-or-branch>` for one item's verdict instead of hand-evaluating removal criteria.

## Pre-flight before starting work

Run this pre-flight before creating a branch, starting a repo-wide rewrite, or amending an existing pull request in a shared repository:

1. **Inspect active worktrees and branches:** run `git worktree list` or `git-worktree-manager status` to see existing worktrees, locks, and stale branches before picking a branch name or amending an existing pull request.
2. **Check active peer sessions:** if a peer broker is in use for the workspace, list active peer sessions so two sessions never amend the same branch or run conflicting repo-wide edits concurrently.
3. **Verify the main checkout:** confirm the main checkout is on the default branch fast-forwarded to `origin/<default>`, never parked on a merged feature branch.
4. **Check cross-repo plan ownership:** before drafting a plan that spans multiple repositories, read the portfolio plan index (`agents/plans/readme.md` in the portfolio repo, when present) to confirm whether the plan belongs in the central `agents/plans/` tree or in a single repository's `plans/`.

## Handing off or pausing a worktree

When handing off or pausing work on a branch or worktree over any channel — peer message, subagent return, or chat — report:

- **Worktree path:** the active worktree directory.
- **Branch name:** the checked-out branch.
- **Check state:** which build, lint, or test checks ran and whether they passed.
- **Unpushed local amends:** push any local amend with `git push --force-with-lease --force-if-includes` before handing off, or state the unpushed amend explicitly so the receiving session never hits divergent local and remote heads.

## Lifecycle commands

Every command that changes state acts by default; pass `--dry-run` to preview without changing anything.

| Stage | Command | Notes |
| --- | --- | --- |
| Start a new worktree | `git-worktree-manager new <branch> [--from <ref>] [--path <dir>] [--who <text>]` | Creates and locks a linked worktree in one step (defaults to `<checkout>.worktrees/<branch>` from `origin/<default>`). |
| Claim an existing worktree | `git-worktree-manager claim [--who <text>] [--worktree <path>]` | Locks a worktree created another way; refuses if locked by someone else. |
| End by landing | Open a pull request | Commits reach the default branch through a PR (or by merging a subagent branch into its parent's PR branch). |
| End by abandoning | `git-worktree-manager finish --abandon --reason <text> [--commit-uncommitted] [worktree]` | Archives the branch locally, verifies the archive, logs the reason, removes the worktree, and deletes the branch; a failed archive or check keeps both. |
| Last step of a session | `git-worktree-manager release` | Unlocks the current worktree and prints its verdict for the next sweep (or run `git-worktree-manager finish` to remove a landed worktree immediately). |
| After a merge | Nothing | The next fetch starts the sweep, which removes unlocked landed worktrees and deletes their local branches. |
| Preview open PRs together | `git-worktree-manager preview <name> [--base <ref>] [--pull-request <number>]... [<ref>...] [--worktree]` | Builds a committed merge chain on `preview/<name>` without a staged index. |
| Recover a lost branch | `git-worktree-manager recover <branch> [--at <time>]` | Recreates a deleted branch from its local archive or event log. |
| Clean build output | `git-worktree-manager clean <worktree>` | Drops build output of a kept worktree (preview with `--dry-run`). |
| Check rules and verdicts | `git-worktree-manager rules` / `git-worktree-manager status [worktree-or-branch]...` | Authoritative removal rules and per-item verdicts. |

- **Previews are read-only:** never build a preview in a worktree with a staged index, and never edit a preview worktree; every fix goes to the pull request it belongs to.
- **Always discover worktrees via `git worktree list` or `git-worktree-manager status`:** worktrees may live in `<checkout>.worktrees/`, `.claude/worktrees/`, or a scratch directory.

## Reading the report and locks

- Any lock blocks removal, and `git-worktree-manager` never breaks a lock on its own.
- A landed worktree locked for over a day is a crashed or forgotten worker's lock; `git-worktree-manager status` reports its lock reason, age, and process liveness.
- A person releases another worktree's lock with `git-worktree-manager release --worktree <path>`.
- An agent never unlocks another session's or person's lock; report the path, branch, and lock reason to the user and ask.

## Human judgment calls

`git-worktree-manager status` reports every kept item and why it was kept.
Bring these to the user by path and branch before removing anything:

- Uncommitted changes, unlanded commits, stashes, or kept gitignored files (project-specific keeps live in tracked `.worktree-keep`).
- Another worker's or person's lock.

Never work around a refusal with `--force`, `git branch -D`, `git stash drop`, or `git clean -f`.

## Disk-floor refusal

When a build is refused for disk space:

1. Run `git-worktree-manager sweep` to remove and clean everything safe.
2. Run `git-worktree-manager status --size` (or with `--repositories <file>` across clones) to find the largest remaining worktrees.
3. Report the largest items to the user and ask before removing anything unlanded.

## Without `git-worktree-manager`

When `git-worktree-manager` is unavailable, remove one worktree at a time with `git worktree remove <path>` and `git branch --delete <branch>` (never `--force` or `-D`), so git refuses dirty trees and unmerged branches.
