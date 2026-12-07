# Tidying branches and worktrees

Report first, apply second, and never remove anything whose content is not provably elsewhere or verified in `~/backups/`.

## Clean up as you go

Prevent worktree and branch buildup during normal work instead of deferring cleanup to periodic sweeps:

- **Immediate post-merge and post-task teardown:** Once a PR merges or a read-only/experiment worktree finishes, remove the linked worktree (`git worktree remove <path>` or `worktrees finish <worktree>`) and delete its merged local branch (`git branch -d <branch>`) right away rather than leaving it for a future sweep.
- **Disposable test and reproduction worktrees:** Remove any worktree created solely for a fail-first TDD run, mutation check, replay, or reproduction before finishing the task so dirty scratch worktrees never pile up.
  Archive any non-ancestor commits worth keeping under `~/backups/` before removal.
- **Clean generated and cache artifacts before leaving:** Remove untracked build or cache dirt (such as `__pycache__`, `.pyc`, or generated lock files) from a finished or merged worktree before exiting, because uncommitted files block automatic worktree sweepers and `git worktree remove`.
- **Unlock before exiting:** If your session or task locks a worktree (`git worktree lock`), run `git worktree unlock <path>` before exiting so the worktree is not left stranded.
  Never unlock a lock owned by a person or another active session.
- **Content-landed branches (`git cherry`):** When a branch's patch has already landed on `origin/<default>` under a different commit SHA (squash or rebase merge, verified with `git cherry origin/<default> <branch>`), archive its ref under `~/backups/` first and remove the superseded worktree and branch promptly.
- **Archive before forced removal:** Before force-removing any unlanded or dirty worktree, archive its commits, ref, and uncommitted files under `~/backups/` using the layout below so history is never lost.

## Tidying branches (`git-worktree-manager branches` / `scripts/tidy-branches.sh`)

Run read-only first to plan:

```bash
git-worktree-manager branches [--repository <checkout>] [--default-branch <branch>] \
  [--remote <remote>] [--keep <pattern>]... \
  [--action delete-local|delete-remote|rebase]... \
  [--format text|json|markdown] [branch...]
```

Or via `scripts/tidy-branches.sh --format markdown`.

- Base resolution: `Base` preference, else default branch of `upstream`, else push remote.
- **Auto/ask actions:** `delete-local` / `delete-remote` when changes are already in base (including squash/rebase merges); `rebase` (plus lease-push when in step with remote) when behind base and conflict-free; `prune-worktrees` for stale entries.
- **Notes (require human decision):** stacked branches, rebase conflicts, diverged or behind remote copies, branches checked out in a worktree, merged branches with an open PR, branches with merge commits since base, and unmerged branches whose upstream is gone.
- Ask with one multi-select per action kind (`Delete these branches already merged into [base]?`, `Rebase these branches onto [base]?`), then apply only approved actions and explicit branch names:

```bash
git-worktree-manager branches --apply --action delete-local --action rebase feature-x feature-y
```

If permissions refuse a delete or force-push, stop and give the user the exact command.

## Tidying worktrees (`worktrees`)

| Goal | Command |
| --- | --- |
| Inspect this repo's worktrees and free space | `worktrees status` |
| Inspect every clone under configured roots | `worktrees status --all` |
| Preview sweep removals and build cleans | `worktrees sweep` |
| Execute previewed sweep | `worktrees sweep --apply` |
| Remove one landed worktree and branch | `worktrees finish <worktree>` |
| Drop build output of a kept worktree | `worktrees clean <worktree> --apply` |

- Always discover worktrees with `git worktree list` (they may live in `.claude/worktrees/`, `<checkout>.worktrees/`, or scratch dirs).
- **Locks:** a Claude Code lock (`claude agent … (pid <pid> start <time>)`) naming a dead process is stale and cleared by sweep; any other lock is a person's—never run `git worktree unlock`.
- **Never remove without asking:** uncommitted changes (`git -C <wt> status --short`), unlanded commits (`git log --oneline <base>..<branch>`), stashes (`git stash list`), or kept gitignored files (`git -C <wt> status --short --ignored`; project-specific keeps live in tracked `.worktree-keep`).
- **Disk-floor refusal:** run `worktrees sweep --apply`, then `worktrees status --all`, and report the largest remaining items before removing anything unlanded.
- **Without `worktrees`:** remove one by one with `git worktree remove <path>` and `git branch --delete <name>` (never `--force` or `-D`).

## Nothing is lost: `~/backups/` archive layout

Remove a branch or worktree without archiving only when its content is provably in the base, on a staying remote branch, or at another ref, with no uncommitted changes, stash, or kept gitignored files.
Otherwise archive locally (never push archives to a remote) and verify before deleting:

- **Unlanded branch or stash:** push to bare repo `~/backups/git-archive/<owner>/<repo>.git` (or `local/<folder>.git`) at `refs/archive/<branch>/<UTC time>` (add `-stash` for stashes, `-2`/`-3` on collision).
  Verify with `git rev-parse`, `git rev-list --objects --missing=error <tip>`, and `git fsck --connectivity-only`.
- **Uncommitted/untracked/kept files:** copy preserving relative paths to `~/backups/worktrees/<owner>/<repo>/<worktree folder>/<UTC time>/` with `git -C <worktree> diff HEAD > changes.diff`, and verify with `diff -r`.
- **README at every level:** keep a `README.md` in `~/backups/`, `~/backups/git-archive/`, `~/backups/worktrees/`, and each `<owner>/`, `<repo>/`, and worktree folder describing contents, origin, timestamp, and restore instructions.
- Name where each removed item's content survives in the final report.
