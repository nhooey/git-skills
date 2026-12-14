# Antigravity CLI harness notes

## `PostToolUse` watcher hook (`git-skills-hooks`)

The `git-skills-hooks` plugin wires `scripts/pull-request-sync-check.sh` as a `PostToolUse` hook matching `Bash|run_command`.
It extracts the command string from Antigravity CLI (`tool_input.CommandLine`, `tool_input.command`, or `toolCall.args.CommandLine`) as well as Claude Code (`tool_input.command`) payloads.

- After a successful `git push`, it runs `git-marshal sync` (preserving `--no-footer` when the live PR body uses a no-footer `pr-body` marker) and reminds the session once per PR to arm a single combined background `run_command` watcher (`git-marshal watch --pr <owner>/<repo>#<number> --comment "<PR title>" --quiet-initial --exit-on-event`).
- After `git-marshal sync` (or a `<cli> pr sync` wrapper), it reminds the session once per PR to arm that watcher, extracting opened or synced PR URLs from tool output or falling back to `gh pr list` via `git-marshal auth exec` when `GH_TOKEN`/`GITHUB_TOKEN` is unset.
- After `nix-flake-bump-cascade run` (or a `<cli> bump run` wrapper) when PR URLs appear in the output, it reminds the session once per opened PR to arm a single combined background watcher for the whole set.
- After `git commit --amend`, it runs `git-marshal check` (preserving `--no-footer` when the live PR body uses a no-footer `pr-body` marker) and reports drift as a `systemMessage`.

Per-session reminder state is stored under `${CLAUDE_PLUGIN_DATA}`, `${PLUGIN_DATA}`, or `$TMPDIR/git-skills-hooks`, keyed by `session_id` or `conversationId`.

## Background PR-set watcher (`run_command`)

Antigravity wakes reactively when a background task exits, so never poll or sleep in a loop.
Whenever a PR or set of PRs is opened or pushed, arm a background shell via `run_command` with `WaitMsBeforeAsync: 500` and `IsDaemon: false`.

### Command shape

Put `--pr <owner>/<repo>#<number>` (repeatable) and `--comment "<PR title>"` first, with `--quiet-initial --exit-on-event` at the end, so the PR identifier and title stay visible in truncated active-task lines:

```bash
git-marshal watch --pr <owner>/<repo>#<number> --comment "<PR title>" --quiet-initial --exit-on-event
```

When another PR or set of PRs is opened later in the session, spawn a separate background watcher shell for that set rather than cancelling or replacing the existing one.

### Re-arming on wakeup

When the background task exits and wakes the session:

1. Handle the emitted event(s): `MERGED`, `CLOSED`, `CHECK`, `COMMENT-*`, or `REVIEW` (see [references/status-line-and-watcher.md](../references/status-line-and-watcher.md)).
2. Drop any merged or closed PRs from the watched set.
3. Immediately re-arm a new `run_command` (`WaitMsBeforeAsync: 500`, `IsDaemon: false`) for any remaining open PRs:

```bash
git-marshal watch --pr <owner>/<repo>#<number> --comment "<PR title>" --quiet-initial --exit-on-event
```

Using `--quiet-initial` establishes a baseline without re-emitting unchanged `STATE` or `REVIEW` lines while still exiting immediately if a PR merged or closed between polls.

## Zero-prompt auto-approval

Add `"command(git-marshal watch)"` to `permissions.allow` in `~/.gemini/antigravity-cli/settings.json` so background watchers arm and re-arm without confirmation prompts:

```json
{
  "permissions": {
    "allow": [
      "command(git-marshal watch)"
    ]
  }
}
```

Keep `git-marshal watch ...` as a standalone command without `cd ... &&` chains, shell variable expansions, or command substitutions so prefix matching stays active.
