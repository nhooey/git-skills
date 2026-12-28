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

The bundled `scripts/pre-push` refuses deleting or non-fast-forward rewriting a remote's default branch (read from `refs/remotes/<remote>/HEAD`, falling back to `master` or `main`), then delegates to the repository's `.git/hooks/pre-push` and `lefthook` via `scripts/forward-hook`.
The root flake's `git-push-force-safely-hooks` package builds a complete `core.hooksPath` directory forwarding every hook documented in `githooks(5)` through `scripts/forward-hook`.
The hooks do not run under `--no-verify` or when a repository overrides `core.hooksPath` locally.

### Automatic `lefthook` forwarding

Repositories using `lefthook` under a global `core.hooksPath` must not run `lefthook install`.
Running `lefthook install` either refuses under a global `core.hooksPath` or resets or overrides `core.hooksPath`, silently shadowing the global `pre-push`, `pre-commit`, and `commit-msg` guards.
Instead, `scripts/forward-hook` invokes `lefthook run --no-auto-install` automatically with the hook's arguments and stdin whenever all of the following hold:

- **Inside a matching work tree:** `git rev-parse --show-toplevel` resolves to the active repository's work tree (skipping bare repositories, `git init`, and unrelated enclosing directories during `git clone`).
- **Config defines the hook:** a supported config file at the repository root (`lefthook`, `.lefthook`, `.config/lefthook`, or `-local` variants with `.yml`, `.yaml`, `.toml`, or `.json`, or `LEFTHOOK_CONFIG`) configures the hook directly or via `extends`/`remotes` (resolved with `lefthook dump --format yaml`), avoiding stderr noise on unconfigured hooks such as `reference-transaction` and `post-checkout`.
- **Binary and guards allow execution:** `lefthook` is on `PATH`, `LEFTHOOK` is neither `0` nor `false`, and `FORWARD_HOOK_LEFTHOOK_ACTIVE` is not already set (preventing re-entrancy when a lefthook job invokes nested `git` commands).

When an executable custom `.git/hooks/<hook>` coexists with a `lefthook` config, `scripts/forward-hook` runs the custom hook first and then `lefthook run --no-auto-install`, spooling non-TTY stdin so both receive identical input.
Legacy stubs written by `lefthook install` in `.git/hooks/<hook>` are detected and skipped when `scripts/forward-hook` handles `lefthook`, preventing double execution.
