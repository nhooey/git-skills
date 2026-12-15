# `github-pull-requests` preferences defaults

Override any setting in `.agents/skills/github-pull-requests.preferences.md` (project scope) or `~/.claude/skills/github-pull-requests.preferences.md` (user scope).
Project preferences override user preferences, which override the defaults below.

- **Write guard:** `remind` (`off` | `remind` | `block`; `deny` accepted as a legacy alias for `block`).
  PreToolUse guard (`git-guard.sh` -> `git-marshal guard`) for raw `gh pr create` / `gh pr edit` / `gh api` PR writes and non-default base retargeting.
- **Watcher reminder:** `remind` (`off` | `remind`).
  Once-per-PR-per-session PostToolUse reminder (`git-post-tool-use.sh` -> `git-marshal post-tool-use`) to arm `git-marshal watch` after pushing or opening a pull request.
- **On merge:** `ask` (`delete-local-branch` | `delete-remote-branch` | `update-default-branch` | `ask` | `none`).
  Post-merge cleanup actions offered when a watched pull request merges.
- **On close without merge:** `ask` (`reopen` | `delete-branch` | `leave-alone` | `ask`).
  Follow-up action offered when a watched pull request closes without merging.
- **Status line format:** `compact` (`compact` | `table` | `json`).
  Default output format for `git-marshal status` summaries.
