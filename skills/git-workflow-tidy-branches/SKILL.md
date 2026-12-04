---
name: git-workflow-tidy-branches
description: "Tidy a repo's branches in two passes: a read-only report from `git-worktree-manager branches` (wrapped by `scripts/tidy-branches.sh`), then an `--apply` pass that acts only on the branches and actions the user chose. Deletes local and remote branches whose changes are already in the base (squash and rebase merges included), rebases branches that replay onto the base without conflicts and force-pushes them with a lease, and flags what needs a person: stacks, conflicts, diverged copies, branches checked out elsewhere. Archives any unlanded commits in a local bare repository under one backup directory before deleting a branch. Use after merging, when branches pile up, or when asked to clean up, prune or rebase branches."
tags: [workflow, interactive, safety]
allowed-tools:
  - Bash
  - Read
  - AskUserQuestion
---

# Tidy branches

_Report first, apply second.
The script decides what is safe from the repository's state alone; the user decides what to act on.
Nothing is deleted or rewritten that the report didn't name, and nothing whose sha moved since the report._

Loading this skill is not a request to tidy now; when you do tidy, use the script rather than reasoning out `git branch --merged` by hand.

## Why `git-worktree-manager branches`

Which branches are merged, which rebase cleanly and which are stacked are facts about the repository, so `git-worktree-manager branches` (also invoked through the bundled `scripts/tidy-branches.sh` shim) works them out the same way every time.
Without `--apply`, it prints the plan and changes nothing:

```bash
git-worktree-manager branches [--repository <checkout>] [--default-branch <branch>] \
  [--remote <remote>] [--keep <pattern>]... \
  [--action delete-local|delete-remote|rebase]... \
  [--format text|json|markdown] [branch...]
```

Or through the bundled shim:

```bash
"${CLAUDE_SKILL_DIR}/scripts/tidy-branches.sh" --format markdown
```

- `--apply`: carry out the selected actions (without it, the command is read-only).
- `[branch...]`: restrict the plan or apply pass to named branches (default: all planned items).
- `--remote <remote>`: remote used for remote deletion and lease-pushed rebases (default `origin`).
- `--keep <pattern>`: repeatable glob pattern of branches to leave untouched.
- `--action <kind>`: repeatable filter limited to `delete-local`, `delete-remote`, or `rebase`.
- `--repository <checkout>`: repository checkout path (default: current directory).
- `--default-branch <branch>`: base branch when `refs/remotes/origin/HEAD` names none.
- `--format text|json|markdown`: output format (default `text`).

## What the report decides

The base is the `Base` preference, or else the default branch of a remote named `upstream`, or else that of the push remote.
A fork's own `main` often holds work upstream hasn't taken, and measured against it every branch would look merged.

| Branch state                                                                 | Plan line                                |
| ---------------------------------------------------------------------------- | ---------------------------------------- |
| Its changes are all in the base: by ancestry, or merging it changes nothing  | `delete-local`, `delete-remote`          |
| Behind the base, replays without conflicts, in step with its remote copy     | `rebase`, then `push`                    |
| Behind, replays cleanly, and has commits its remote copy lacks               | `rebase`, and a note to push it yourself |
| On another unmerged branch, or under one                                     | note: stacked                            |
| Rebasing it conflicts                                                        | note                                     |
| It and its remote copy each have commits the other lacks                     | note                                     |
| Its remote copy has commits it lacks                                         | note                                     |
| Checked out in a worktree                                                    | note                                     |
| Merged, but its pull request is still open                                   | note                                     |
| Has merge commits since the base                                             | note                                     |
| Its upstream branch is gone, but it isn't merged                             | note                                     |
| Matches a `Keep` pattern, or is the base                                     | nothing                                  |

Stale worktree entries get `prune-worktrees`.
Each action line starts with `ask` or `auto`, from the preferences, and each note with `note`; the first line names the base and its sha.

## Doing it

1. **Run the report** and read it whole.
2. **Ask about the `ask` lines.**
   One multi-select AskUserQuestion per kind, with `All` and `None` first, then one option per branch:
   - `Delete these branches already merged into [base]?`, with options `Delete local branch [name]` and `Delete remote branch [remote]/[name]`.
   - `Rebase these branches onto [base]?`, with options `Rebase [name]`, ending `, then push to [remote]` when the plan pushes it.
3. **Apply** only the branches and actions the user approved:

   ```bash
   git-worktree-manager branches --apply --action delete-local --action rebase feature-x feature-y
   ```

   Pass `--action` and explicit branch names so nothing unapproved is touched.
   Every unlanded commit is archived in the local bare backup repository before deletion, and every rebased branch is pushed with `--force-with-lease`.
4. **Report the notes.**
   They are the branches that need a person: name each with its reason and what would settle it.
   Stacks go to a stack tool, such as `git rebase --update-refs` or git-spice's `gs repo restack`, not to this script.
   A branch checked out in a worktree goes to `git-workflow-tidy-worktrees`, which removes the worktree first.
   A noted branch the user wants deleted is archived first, as [Nothing is lost](#nothing-is-lost) says.

If the agent's permission layer refuses a force-push or a delete, stop and give the user the exact `apply` input or `git push` line to run themselves; don't rewrite it into a form the layer allows.

## Nothing is lost

A branch is removed only when its content is provably somewhere else, or after it is archived:

- **Provably elsewhere:** its changes are in the base (the report's `delete-local` and `delete-remote` lines), its tip is on a remote branch that stays, or it points at the same commit as another ref.
- **Otherwise, archive it first:** any other branch the user wants gone, such as a noted one whose upstream is gone or a diverged local copy, is archived before it is deleted, and deleted only once the archive checks out.

### The archive

Archives live in local bare repositories under one backup directory, `~/backups/git-archive/`, and are never pushed to a remote:

- **One bare repository per project:** `<owner>/<repo>.git`, named from the clone's `origin` URL, or `local/<folder>.git` for a clone with no `origin`.
- **One ref per archived branch:** `refs/archive/<branch>/<UTC time>`, at the branch's tip, with `-2`, `-3` added to a name that is taken.
- **The check:** an archive counts once `git rev-parse` of its ref in the bare repository gives the branch's tip, `git rev-list --objects --missing=error <tip>` passes there, and so does `git fsck --connectivity-only`.
  A branch whose archive fails the check stays.

```bash
archive="$HOME/backups/git-archive/<owner>/<repo>.git"
[ -d "$archive" ] || git init --bare "$archive"
git push "$archive" "<tip>:refs/archive/<branch>/$(date -u +%Y-%m-%dT%H%M%SZ)"
```

### A README at every level

Every folder from the backup directory down to the owner folder holds a `README.md` saying what it holds, where it came from, when and why, so someone finding it later knows what it is and whether it can go:

- `~/backups/README.md` lists each folder under it with one line on what it holds.
- `~/backups/git-archive/README.md` gives the layout above, the check, and how to restore a branch from an archive.
- `~/backups/git-archive/<owner>/README.md` lists that owner's repositories.

Read the READMEs that exist and match them.
When an archive adds a folder or a repository, update the README above it in the same step; a missing README is written before the first archive goes in.

To restore a branch, list its archives and fetch the one wanted:

```bash
git ls-remote "$archive" 'refs/archive/<branch>/*'
git fetch "$archive" "refs/archive/<branch>/<time>"
git branch <branch> FETCH_HEAD
```

The final report names, for each branch removed, where its content survives: the base, a remote branch, another ref or an archive ref.

## Preferences

Keep project-specific defaults (such as `Keep` patterns or default `--remote` / `--action` choices) in this skill's preferences files, and pass them as flags to `git-worktree-manager branches`.

- **Project:** `.agents/skills/git-workflow-tidy-branches.preferences.md` in the project, committed with the change it belongs to.
- **User:** `git-workflow-tidy-branches.preferences.md` beside this skill's folder, managed by the user's configuration rather than edited directly.

## When to apply

- Just merged a pull request: delete its branch, and rebase the ones behind.
- `git branch` lists more branches than are in flight.
- The user asks to clean up, prune or rebase branches, or to bring them up to date with the base.
- About to delete a branch the report didn't plan: archive it first.

## Your preferences

!`cat "$(dirname "${CLAUDE_SKILL_DIR}")/git-workflow-tidy-branches.preferences.md" "${CLAUDE_PROJECT_DIR}/.agents/skills/git-workflow-tidy-branches.preferences.md" 2>/dev/null || true`

If your agent doesn't run the line above, read these files yourself if they exist: `git-workflow-tidy-branches.preferences.md` next to this skill's folder, then `.agents/skills/git-workflow-tidy-branches.preferences.md` in the project.
A project's file overrides the user's, and the user's overrides this skill's defaults.

## Related skills

When one of these applies and it's in your skill listing, load it without asking.
If it isn't in your listing, tell the user which skill is missing and ask whether to install it from the same collection this skill came from; don't apply it from memory.

- `git-hygiene-push-force-safely`: why every force-push carries a lease, as the script's do.
- `git-workflow-tidy-worktrees`: removing the worktree a branch is checked out in, before the branch.
- `github-policy-auto-delete-merged-branches`: makes GitHub delete the remote head branch on merge, leaving only the local copy to tidy.
- `github-workflow-pull-request-stacked`: restacking the branches this skill only flags.
- `github-workflow-pull-request-watcher`: fires this cleanup when a pull request merges.
