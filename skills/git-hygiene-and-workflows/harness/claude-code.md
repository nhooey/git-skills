# Claude Code harness notes

## Skill hooks

This skill ships two non-blocking `PreToolUse` Bash hooks under `scripts/`:

- `scripts/detect-noise-commits.sh`: on `git push`, inspects `@{push}..HEAD` (falling back to `@{upstream}..HEAD`) and emits a `systemMessage` when subjects look like throwaway fixups (`fixup!`, `squash!`, `amend!`, "fix typo", "oops", "wip", "make it compile").
- `scripts/inspect-staged-diff.sh`: on `git commit`, scans staged added lines (or `git diff HEAD` for `-a`) for credentials, private keys, `.env` files, and debug logging (`console.log`, `debugger;`, `binding.pry`, `dbg!`), emitting a `systemMessage`.
- `scripts/record-model-usage.sh` (`Stop` and `SubagentStop`, shipped in the `git-skills-hooks` plugin): incrementally sums assistant `message.usage.output_tokens` by `message.model` from each hook's transcript into `${GIT_MARSHAL_MODEL_COUNTS_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/git-marshal/model-counts}/<session_id>.json` under an exclusive file lock for `git-marshal prepare-commit-msg`.

Because Claude Code does not substitute `${CLAUDE_SKILL_DIR}` inside hook commands, invoke them by probing `${CLAUDE_PROJECT_DIR:-.}/.claude/skills/git-hygiene-and-workflows/scripts/<script>` then `$HOME/.claude/skills/git-hygiene-and-workflows/scripts/<script>`.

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
