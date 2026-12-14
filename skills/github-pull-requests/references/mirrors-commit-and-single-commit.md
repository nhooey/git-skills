# Commit-mirrored and single-commit pull requests

## Single-commit policy

A PR holds one commit by default, written as a single semantic delta.
Several commits are allowed only when each builds and passes on its own and the lead commit declares an allowed reason in a `Multi-commit: <reason>` trailer:

| Reason | Kept apart |
| --- | --- |
| `refactor-split` | a refactor from the behaviour change it enables |
| `vendored-import` | a vendored or generated import from edits to it |
| `run-snapshot` | several finished runs, one commit each |
| `subtree-import` | a subtree or unrelated-history merge import (pass `--allow-merge-commits`) |

Never include `fixup!` / `squash!` commits, commits already on the base branch, or a commit cherry-picked onto every branch of a stack (land it once and stack on it).

### Squashing without interactive rebase

1. Only `fixup!` commits besides the main one: `git rebase --autosquash origin/<base>`.
2. Otherwise: `git reset --soft $(git merge-base origin/<base> HEAD)` and commit anew with a single-delta message.
3. Force-push with `--force-with-lease` and re-sync the PR body.

Preferences keys (defaults: `Multiple commits: refuse`, `Allowed reasons: refactor-split, vendored-import, run-snapshot, subtree-import`, `Squash: ask`).
`git-marshal check` exits 4 on disallowed multi-commit PRs when set to `refuse`.

## PR mirrors its commit

- **Title = lead commit subject, body = lead commit body + attribution footer** (inherited from `Assisted-by: <harness>:<model>` trailers across the commit range, merged in first-seen order from the lead commit and omitting the line when none exists, keeping only the invisible `pr-body` marker; see `git-hygiene-and-workflows` `references/commit-messages.md` for how commits stamp `Assisted-by:`).
- **Subject:** plain capitalized imperative, `<= 72` characters, no `type(scope): ` prefixes.
- **No default PR template:** omit `## Summary` and `## Test plan` unless explicitly requested or required by a checked-in template.
- **Formatting:** wrap file paths, CLI flags, commands, environment variables, and code identifiers in backticks, and wrap commit body prose at `72` columns (enforced by `git-marshal`, exempting code blocks, tables, URLs/unbreakable tokens, and trailers).
  `git-marshal sync` automatically unwraps soft-wrapped paragraphs when syncing the commit body to the GitHub PR description so the PR body flows naturally.
- **Multi-commit synthesis:** the lead commit's body states only what no single commit says (how commits relate, why they share a PR, what to review across them) and references commits by their subject, never by copying their bodies.
- **GitHub subject truncation:** GitHub clips subjects past `72` characters; keep subjects `<= 72` characters by tightening the summary.

## `git-marshal`

Never open or edit a PR with `gh pr create`, `gh pr edit`, or `gh api` with a title, body, or `--fill`.
Run `git-marshal` directly from `PATH` (pass `-C <dir>` before the subcommand to target another repository or worktree without `cd`):

```bash
git-marshal [-C <dir>] <render|sync|check> [--base <branch>] [--head <branch>] [--pr <N>] [--repo <owner/repo>] \
  [--range <a>..<b>] [--lead <sha>] [--trailers drop|keep] [--footer <text> | --no-footer] [--allow-merge-commits] [--verbatim] [--quiet]
# `sync` also accepts: [--draft] [--dropped-text-saved <file>] [--force]
# Wrap remaining `gh` calls when GH_TOKEN/GITHUB_TOKEN is unset:
git-marshal auth exec --reason "<why>" -- gh <args...>
```

- **Exit codes:** `0` synced/in-sync, `1` drift, `2` usage/refused range, `3` hand-edited body holds text missing from commits (sync refused), `4` disallowed multi-commit PR.
- **Unwrapping and linking:** `git-marshal sync` automatically unwraps soft-wrapped paragraphs and hanging-indent list items onto single lines so the GitHub PR description flows naturally while keeping headings, code fences, tables, and hard breaks; pins `path:line` to the commit SHA; qualifies cross-repo refs; drops trailers from body.
- **Stack linking:** when `--base` is not the default branch, `sync` links the chain of open PRs with `gh stack link` and `check` flags an unlinked PR as drift.
- **Re-sync after every amend:** GitHub derives title/body only on creation; run `git-marshal sync` after amending and pushing.
- **Hand-edited bodies (exit 3):** fold live text into the commit message, push with `--force-with-lease`, and re-sync; or, for obsolete text, save the live body (`gh pr view <N> --json …`) and run `git-marshal sync --dropped-text-saved <file>`.
- **Prose list warning:** `check` warns on sentences listing 3+ comma-separated items (`- Prose list warning: off` silences it).
- Pass `--verbatim` only when exact byte-for-byte line breaks must reach GitHub.

## CC Safety Net enforcement

This repo also ships `.cc-safety-net/rules/github-pr-body-via-git-marshal/rulebook.json` (format 2), which blocks raw `gh pr create` body/fill flags (`--body`, `-b`, `--body-file`, `-F`, `--fill`, `--fill-first`) and raw `gh pr edit` body flags (`--body`, `-b`, `--body-file`, `-F`), redirecting to `git-marshal sync` and `git-marshal edit-body`.
When a block reason is tagged `[github-pr-body-via-git-marshal/<rule>]`, use the named `git-marshal` command instead of working around it.
