# Antigravity CLI harness notes

## Background PR-set watcher (`run_command`)

Antigravity wakes reactively when a background task exits, so never poll or sleep in a loop.
Whenever a PR or set of PRs is opened or pushed, arm a background shell via `run_command` with `WaitMsBeforeAsync: 500` and `IsDaemon: false`.

### Command shape

Pass `--exit-on-event` and one repeatable `--pr <owner/repo#num>` flag per PR in the set:

```bash
git-marshal watch --exit-on-event --pr <owner/repo#num> [--pr <owner/repo#num> ...]
```

When another PR or set of PRs is opened later in the session, spawn a separate background watcher shell for that set rather than cancelling or replacing the existing one.

### Re-arming on wakeup

When the background task exits and wakes the session:

1. Handle the emitted event(s): `MERGED`, `CLOSED`, `CHECK`, `COMMENT-*`, or `REVIEW` (see [references/status-line-and-watcher.md](../references/status-line-and-watcher.md)).
2. Drop any merged or closed PRs from the watched set.
3. Immediately re-arm a new `run_command` (`WaitMsBeforeAsync: 500`, `IsDaemon: false`) with `--quiet-initial --exit-on-event` for any remaining open PRs:

```bash
git-marshal watch --quiet-initial --exit-on-event --pr <owner/repo#num> [--pr <owner/repo#num> ...]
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
