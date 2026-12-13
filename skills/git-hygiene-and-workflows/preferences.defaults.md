# `git-hygiene-and-workflows` preferences defaults

Override any setting in `.agents/skills/git-hygiene-and-workflows.preferences.md` (project scope) or `~/.claude/skills/git-hygiene-and-workflows.preferences.md` (user scope).
Project preferences override user preferences, which override the defaults below.

- **Push mode:** `ask` (`1` | `2` | `3` | `direct` | `pr` | `ask`).
  Mode `1` pushes directly to the default branch, mode `2` always uses feature branches and pull requests, and mode `3` / `ask` prompts before pushing.
- **On a feature branch:** `ask` (`push-branch-only` | `push-branch-and-open-pr` | `fast-forward-main` | `merge-into-main` | `ask`).
  Follow-up action when pushing commits from a feature branch.
- **Conventional commits:** `auto` (`auto` | `on` | `off`).
  Follow the repository's existing commit style (`auto`), enforce Conventional Commits (`on`), or disable Conventional Commits (`off`).
- **Inspect staged diff:** `remind` (`off` | `remind` | `block`; `deny` accepted as a legacy alias for `block`).
  PreToolUse debug-logging check (`inspect-staged-diff.sh`) before `git commit`.
- **Commit message check:** `block` (`off` | `remind` | `block`; `deny` accepted as a legacy alias for `block`).
  `commit-msg` validation run by `git-marshal commit-msg`.
- **Noise commit check:** `remind` (`off` | `remind` | `block`; `deny` accepted as a legacy alias for `block`).
  Push-time check for throwaway fixup or WIP commits (`git-marshal pre-push` and `git-marshal guard`).
- **Branch naming check:** `remind` (`off` | `remind` | `block`; `deny` accepted as a legacy alias for `block`).
  Guardrail on new branch names created via `git switch -c`, `git checkout -b`, `git branch`, or `git worktree add`.
