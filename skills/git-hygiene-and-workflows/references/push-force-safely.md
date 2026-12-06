# Force-pushing safely

Always force-push with `--force-with-lease`, never plain `--force` or `-f`.

```bash
git push --force-with-lease --force-if-includes
```

## Rules

- **If rejected, stop and inspect:** fetch, inspect the remote tip, and rebase or coordinate instead of upgrading to `--force`.
- **Close the autofetch hole:** `--force-if-includes` (Git ≥ 2.30) requires the remote-tracking tip to be reachable from the local branch's reflog so a background fetch cannot silently satisfy the lease.
- **Pin exact SHA on shared branches:** `git push --force-with-lease=<branch>:<expected-sha>` checks the exact expected tip without consulting the remote-tracking ref.

## Global `pre-push` hook and forwarding

The bundled `scripts/pre-push` refuses deleting or non-fast-forward rewriting a remote's default branch (read from `refs/remotes/<remote>/HEAD`, falling back to `master` or `main`), then delegates to the repository's `.git/hooks/pre-push` via `scripts/forward-hook`.
The root flake's `git-push-force-safely-hooks` package builds a complete `core.hooksPath` directory forwarding every hook documented in `githooks(5)` through `scripts/forward-hook`.
The hooks do not run under `--no-verify` or when a repository overrides `core.hooksPath` locally.
