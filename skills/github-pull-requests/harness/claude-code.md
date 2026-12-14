# Claude Code harness notes

## `git-skills-hooks` plugin

Two hooks from `scripts/` ship in the `git-skills-hooks` Claude Code plugin (built by the root flake's `hooks-plugin` package and enabled in managed settings through `agent-plugins-nixpkgs`):

- `scripts/git-guard.sh` (`PreToolUse` on `Bash|run_command`): delegates to `git-marshal guard` for PR write checks (`gh pr create` / `gh pr edit` with `--body`, `--body-file`, `--fill`, `--fill-first`, or `--title`, `gh api` POST/PATCH to `pulls`, and `gh pr edit --base` onto a non-default branch) as well as push-mode, noise-commit, restore, and branch-name checks (`git push`, `git switch`, `git checkout`, `git restore`, `git branch`, `git worktree`).
  `- Write guard: off|remind|block` configures the mode (`deny` accepted as a legacy alias for `block`).
- `scripts/pull-request-sync-check.sh` (`PostToolUse` on `Bash|run_command`): after a successful `git push`, runs `git-marshal sync` and emits a once-per-PR-per-session `additionalContext` reminder to arm `git-marshal watch` (tracked under `${CLAUDE_PLUGIN_DATA}`, `${PLUGIN_DATA}`, or `$TMPDIR`, skipped on direct-to-main pushes in Mode 1); also reminds after `git-marshal sync` (or `<cli> pr sync`) and after `nix-flake-bump-cascade run` (or `<cli> bump run`) when PRs are opened; after `git commit --amend`, runs `git-marshal check` and reports drift as a `systemMessage`.

Do not also wire these hooks in `settings.json`, or they will run twice per Bash call.

## Background `Monitor` tool

Arm `git-marshal watch --pr <owner>/<repo>#<number> --comment "<PR title>" --quiet-initial --exit-on-event` (or `scripts/pull-request-monitor.sh`) with the `Monitor` tool and `timeout_ms: 1800000` (30 minutes, the maximum allowed; `persistent: true` is ignored).
Putting `--pr` and `--comment` first keeps the PR identifier and title visible in truncated active-task lines while `--quiet-initial --exit-on-event` sit at the end.
When the expiry notice arrives, immediately re-arm with `--quiet-initial` so the first poll establishes a baseline without repeating `STATE OPEN REVIEW none` while still emitting `MERGED` or `CLOSED`.

## `AskUserQuestion` splits (4-option cap)

### Change-set prompt

Split the 8 change-set options across three `multiSelect: true` questions, omitting `All`/`None` because each question contains a mutually exclusive pair:

- **Q1 (Local actions):** `Local actions for the change-set on branch [branch-name] ([N] files)?` — `Stage — git add the changed files`, `Commit — new commit`, `Amend — fold into the last commit`.
- **Q2 (Push actions, omitted when Mode 1/2 is saved and state is normal):** `Push the change-set on branch [branch-name]?` — `Push — regular git push`, `Force — git push --force-with-lease`.
- **Q3 (PR follow-up):** `PR follow-up for [PR #N | new PR] on branch [branch-name]?` — `Open Pull Request — from the HEAD commit`, `Re-derive PR name + title — PATCH from HEAD commit`, `Monitor + react — arm github-workflow-pull-request-watcher`.

### On-merge and on-close pickers

- **On merge** (multi-select with `All` and `None` first): `PR [#N] merged into [base-branch]. Cleanup actions? Your answer is saved for [project].` with options `Delete local branch [branch-name]`, `Delete remote branch [branch-name]`, `Update local [default-branch] from origin` (omitting already-answered keys).
- **On close without merge** (single-select): `PR [#N] was closed without merging. What now? Your answer is saved for [project].` with options `Reopen PR [#N]`, `Delete branch [branch-name] locally and on remote`, `Leave branch [branch-name] alone`.

Save watcher answers in `$CLAUDE_PROJECT_DIR/.agents/skills/github-workflow-pull-request-watcher.preferences.md`.

## Claude in Chrome browser drafting

Load `coding-agent-browser-workflows` and `chrome-browser` before the first browser call.

1. Open the GitHub surface in a new tab (`tabs_context_mcp`, `tabs_create_mcp`, `navigate`) and take a screenshot; stop if GitHub prompts for sign-in.
2. Locate the editor with `find`, fill via `form_input` (falling back to `computer` `type` if dropped), and read back.
3. Click **Preview**, screenshot, and verify tables, fences, and `owner/repo#N` links.
4. Read `scripts/highlight-preview.js` and pass its text to `javascript_tool` to box active Preview editors and title fields in red (`[]` means Preview is not selected).
5. Raise the tab on macOS with `bash scripts/focus-chrome-tab.sh '<url-prefix>'` before calling `AskUserQuestion`.
6. Ask with options **I'll send it**, **Change it**, **Discard it**; on **I'll send it**, run `clearDraftHighlight()` via `javascript_tool` and name the submit button for the user to click (never click it yourself).
7. To discard, clear the textarea through `HTMLTextAreaElement.prototype.value` setter and dispatch an `input` event so GitHub does not restore the unsent draft.

## Your preferences

!`cat "$(dirname "${CLAUDE_SKILL_DIR}")/github-pull-requests.preferences.md" "${CLAUDE_PROJECT_DIR}/.agents/skills/github-pull-requests.preferences.md" 2>/dev/null || true`

If your agent does not run the line above, read `github-pull-requests.preferences.md` beside this skill's folder, then `.agents/skills/github-pull-requests.preferences.md` in the project.
Project preferences override user preferences, which override defaults.
`git-marshal` and the hooks plugin also read `.agents/skills/github-hygiene-pull-request-mirrors-commit.preferences.md`, `.agents/skills/github-hygiene-single-commit-pull-requests.preferences.md`, `.agents/skills/github-workflow-pull-request-watcher.preferences.md`, and `.agents/skills/github-workflow-pull-request-status-line.preferences.md` when present.
