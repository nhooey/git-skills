# Inspect before committing and curate unpushed history

## Inspect before committing

1. Inspect the working tree before staging: `git status`, `git diff`, `git diff --stat`.
2. Stage only paths owned by this commit (`git add <paths>`); split mixed concerns with `git add -p <paths>`, `git restore --staged -p <paths>`, or `git apply --cached <patch>` when no interactive terminal is available.
3. Review `git diff --cached` for secrets/tokens, leftover debug logging (`console.log`, `dbg!`, `debugger;`, `binding.pry`), and unrelated formatting churn.
4. Run fast local checks (tests, lint, typecheck) before committing.

## Curate unpushed commits

- **Squash noise before pushing:** fold throwaway commits ("fix typo", "oops", "wip", trial-and-error iterations) into their parent via `git rebase -i <base>` (or `GIT_SEQUENCE_EDITOR` non-interactively), preserving any real lesson in the surviving commit body or a code comment.
- **Amend forward into unpushed commits:**
  - Latest commit: stage changes, then `git commit --amend`.
  - Older unpushed commit: `git commit --fixup=<sha>`, then `git rebase --autosquash <base>` (Git ≥ 2.44) or `GIT_SEQUENCE_EDITOR=: git rebase -i --autosquash <base>` (older Git).
- Keep genuinely separate concerns as separate commits.
- Once commits are pushed, follow [push-force-safely.md](push-force-safely.md) and re-sync any open PR.
- **Rewriting and updating pushed branches:** rewrite history only in the worktree that has the branch checked out, and push at once with `--force-with-lease` so the local branch and the pull request's head never diverge.
  After the first push, merge the default branch into the branch (from its own worktree) rather than rebasing onto it.
  When restacking dependent branches, restack each branch in its own worktree.
- When batch-rebasing multiple open pull requests after a default-branch merge, follow `github-pull-requests` (`references/stacked-pull-requests.md`) to avoid spawning concurrent full builds.

## Bundled hooks

- `scripts/inspect-staged-diff.sh` (with `scripts/inspect_staged_diff.py`, wired in `git-skills-hooks` on `PreToolUse` `Bash|run_command`): scans staged added lines (or `git diff HEAD` for `-a`) for leftover debug logging; defaults to `remind` mode (`off|remind|block`, with `deny` as a legacy alias).
- Generated `pre-commit`, `commit-msg`, and `pre-push` hooks (`git-push-force-safely-hooks`): run `gitleaks git --staged` on `pre-commit` (blocking staged secrets), `git-marshal commit-msg` on `commit-msg`, and default-branch + `git-marshal pre-push` noise-commit checks on `pre-push` before forwarding to repository hooks.
