# Avoid sweeping git operations

Name the paths and refs you inspected and own, and prefer refusing variants over destructive sweeps in shared working trees.

## Commands to avoid and safe alternatives

| Avoid | What it sweeps | Run instead |
| --- | --- | --- |
| `git add -A`, `--all`, `.`, `:/`, `*`, `-u` | every changed and (except `-u`) untracked file | `git add <paths>`, or `git add -p <paths>` |
| `git commit -a`, `-am` | every tracked change, staged or not | `git add <paths>` then `git commit` |
| `git restore --staged .` or `:/`, `git reset` (no path) | everything anyone staged | `git restore --staged <paths>` |
| `git stash`, `git stash -u` (no pathspec) | every change in the tree | `git stash push -- <paths>`, or a separate worktree |
| `git stash drop`, `git stash clear` | stash entries you did not create | `git stash list`, then drop only your own entry by current index |
| `git checkout .`, `git checkout -- .`, `git restore .` | every unstaged edit | `git diff <path>`, then `git restore <path>` for owned paths |
| `git reset --hard` | every staged and unstaged change | `git reset --keep <commit>` |
| `git clean -f`, `-fd`, `-fdx` | every untracked file (`-x`: ignored too, including `.env`) | `git clean -n` to list, then remove named paths you created |
| `rm <tracked-or-staged>`, `trash <tracked-or-staged>` | bypasses Git index checks on tracked or staged paths | `git rm <path>` or `git rm -r <dir>` (use `rm` / `trash` strictly for untracked, unstaged paths) |
| `git branch -D` | unmerged commits | `git branch -d` |
| `git push --force` | unfetched remote commits | `git push --force-with-lease --force-if-includes` |
| `git push --all`, `--mirror`, `--tags` | every local branch or tag | `git push origin <branch>`, `git push origin <tag>` |
| `git checkout <branch>`, `git switch` in a shared checkout | the branch under other sessions | `git worktree add .worktrees/<name> -b <branch>` |
| `git worktree remove --force`, `git worktree unlock` | uncommitted work or another worker's lock | `git-worktree-manager finish` / `git-worktree-manager release` |
| `git update-ref -d`, `git update-ref --stdin` | refs with no archive or landed check | `git-worktree-manager finish --abandon --reason <text>` |
| `git gc --prune=now`, `git reflog expire`, `git prune` | reflog and unreachable commits the rescue pass archives | leave gc to git defaults or ask first |
| `git commit --no-verify`, `git push --no-verify` | all hooks | fix what the hook reports |
| `git config --global ...`, `--system` | every repo on the machine | `git config --local ...`, or ask first |

## When the user asks for a sweep

Show what the command will touch first (`git status`, `git clean -n`, `git stash list`, `git branch --no-merged`), state what would be lost, and run it only after confirmation.
A general instruction to "clean up" or "start fresh" is not a request for a sweep.

## CC Safety Net enforcement

This repo ships two CC Safety Net rulebooks:

- `rulebooks/git-avoid-sweeping-operations/rulebook.json` (format 1): blocks subcommand-plus-flag sweeps and worktree-lifecycle bypasses (`git add -A`, `--no-verify`, `git worktree unlock`, `git update-ref -d`/`--stdin`, `git gc --prune=now`, `git reflog expire`, combined short options, and `git -C <dir>` forms).
- `rulebooks/git-avoid-sweeping-operations-with-exclusions/rulebook.json` (format 2): blocks bare `git stash`, `git config --global` writes, `git prune`, and `git-worktree-manager` / `worktrees release --worktree` (does not see past `git -C <dir>`).

When a block reason is tagged `[git-avoid-sweeping-operations/<rule>]` or `[git-avoid-sweeping-operations-with-exclusions/<rule>]`, use the named alternative instead of working around it.
