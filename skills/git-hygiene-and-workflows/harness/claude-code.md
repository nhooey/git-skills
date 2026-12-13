# Claude Code harness notes

## Skill hooks

This skill's live hooks ship through two Nix-built packages rather than inline settings commands:

- `git-skills-hooks` plugin (`hooks-plugin` in the root flake):
  - `scripts/inspect-staged-diff.sh` (`PreToolUse` on `Bash|run_command`): runs a minimal `*git*commit*` shell prefilter and delegates to `scripts/inspect_staged_diff.py` (`python3 -I -S`) to scan staged added lines (or `git diff HEAD` for `-a`) for leftover debug logging (`console.log`, `debugger;`, `binding.pry`, `dbg!`, `var_dump`, `breakpoint()`).
    Defaults to `remind`; set `- Inspect staged diff: off|remind|block` (`deny` accepted as a legacy alias for `block`) in preferences.
  - `scripts/record-model-usage.sh` (`Stop` and `SubagentStop`): incrementally sums assistant `message.usage.output_tokens` by `message.model` from each hook's transcript into `${GIT_MARSHAL_MODEL_COUNTS_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/git-marshal/model-counts}/<session_id>.json` under an exclusive file lock for `git-marshal prepare-commit-msg`.
- Global `core.hooksPath` (`git-push-force-safely-hooks` in the root flake):
  - `pre-commit`: runs `gitleaks git --staged` (`block` on staged secrets) before forwarding to the repository's `.git/hooks/pre-commit`.
  - `commit-msg`: runs `git-marshal commit-msg "$1"` before forwarding to the repository's `.git/hooks/commit-msg`.
  - `pre-push`: refuses deleting or rewriting the remote's default branch and delegates noise-commit checks to `git-marshal pre-push` before forwarding to `.git/hooks/pre-push`.

## Force-push allow rule

To let Claude Code force-push rebased feature branches without prompting, pair this allow rule in user settings with the root flake's `git-push-force-safely-hooks` package wired into `core.hooksPath`:

```json
{ "permissions": { "allow": ["Bash(git push --force-with-lease=*)"] } }
```

## Interactive pickers

Use `AskUserQuestion` with the fixed literal prefixes defined in [../references/push-mode.md](../references/push-mode.md), [../references/worktree-lifecycle.md](../references/worktree-lifecycle.md), and [../references/retire-landed-branches.md](../references/retire-landed-branches.md).
For branch tidying, open each multi-select with `All` and `None` first.

## Your preferences

!`cat "$(dirname "${CLAUDE_SKILL_DIR}")/git-hygiene-and-workflows.preferences.md" "${CLAUDE_PROJECT_DIR}/.agents/skills/git-hygiene-and-workflows.preferences.md" 2>/dev/null || true`

If your agent does not run the line above, read `git-hygiene-and-workflows.preferences.md` beside this skill's folder, then `.agents/skills/git-hygiene-and-workflows.preferences.md` in the project.
Project preferences override user preferences, which override defaults.
Also check `.agents/skills/git-workflow-push-mode.preferences.md`, `.agents/skills/git-workflow-retire-landed-branches.preferences.md`, and `.agents/skills/git-workflow-worktree-lifecycle.preferences.md` when present.
