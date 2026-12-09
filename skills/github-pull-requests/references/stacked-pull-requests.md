# Stacked pull requests

A PR whose base is not the default branch must belong to a linked GitHub stack; never open an unlinked PR against another feature branch.

## Tool selection by access model

| Case | Access | Tool |
| --- | --- | --- |
| §A: Repo you control | Write access, linear chain | `gh stack` (or Graphite `gt` for branching stacks / existing `gt` users) |
| §B: Fork-only upstream | No upstream push access | Plain git (`git rebase --update-refs`) + draft PRs + `Depends on #N` |
| §C: Upstream branch-prefix grant | Push under `users/<user>/` | `gh stack` or `gt submit --stack` with required prefix (including trailing `/`) |

Never mix `gt` and `gh stack` on the same stack.

## §A: Repo you control (`gh stack`)

```bash
gh extension install github/gh-stack
gh stack init
gh stack add -Am "feat: first change"
gh stack add -Am "feat: second change"
gh stack submit --auto --open   # --auto avoids interactive editor in agent sessions
```

- Re-sync each PR's title and body afterward with `git-marshal sync --base <branch below>`.
- **Adopt an existing hand-built stack:** `gh stack init --base main <bottom> <top>` then `gh stack sync`; or without local tracking, `gh stack link <bottom> … <top>`.
- **Merge:** when the repository provides a stack-merge wrapper (such as `<cli> merge-stack` for a stack or `<cli> merge` for a single pull request), use it so the stack's branches are tested together and merged bottom first.
  Otherwise use `gh stack merge <num> --merge --yes` (never `gh pr merge`, which fails on stacked PRs); beware that a bare number matches a stack number before a PR number, so when ambiguous check out the stack and run `gh stack merge --merge --yes`.
- **Rewriting and restacking in worktrees:** rewrite history only in the worktree that has the branch checked out, and push at once with `--force-with-lease` so the local branch and the pull request's head never diverge.
  After the first push, merge the default branch in rather than rebasing onto it, and restack each branch in its own worktree.
- **Sync after merge:** `gh stack sync --prune`; inspect stdout ("Stack synced" / "Branches synced") because non-interactive `sync` exits 0 even when stopped by divergence.
- **Conflicts:** `gh stack rebase`, resolve, `git add <files>`, `gh stack rebase --continue` (or `--abort`).
  Keep other worktrees owning stack branches clean and idle during `rebase`/`sync`.
- **If force-pushing PR branches is forbidden:** open each PR with `git-marshal sync --base <branch below>` (which runs `gh stack link`) and propagate lower changes via `git merge` instead of restacking.
- **Graphite (`gt`) for branching stacks:** `gt init --trunk main`, pass `--no-interactive` in agent sessions, `gt create -am ...`, `gt submit --stack`, `gt sync`.

## §B: Fork-only upstream

Cross-fork native stacks are unsupported, so all PRs target `upstream/main`:

1. Open PR #1 as ready for review; open later PRs as **drafts** (the only merge-ordering gate) with `Depends on #<parent>` in the body and `[2/N]` title prefixes.
2. When PR #1 merges, restack in one command (Git ≥ 2.38):

```bash
git fetch upstream
git switch <top-branch>
git rebase --update-refs upstream/main
git push --force-with-lease origin <branch-1> <branch-2>   # name every moved branch
```

3. Mark the next PR ready for review (`--update-refs` skips branches checked out in other worktrees).

## §C: Upstream with topic-branch push grant

Confirm `origin` = fork and `upstream` = target repo, apply the project's required branch prefix (including trailing `/`), and check whether the project's merge bots support native stacks before choosing `gh stack` over `gt`.

## Batch-rebasing stacks and parallel waves

When multiple open pull requests need rebasing after a default-branch merge, rebase them in a single pass instead of launching `N` concurrent full `nix flake check` builds that thrash CPU and the Nix daemon:

- **Fast per-PR verification:** run a cheap compile, lint, or unit check (`cargo clippy --all-targets`, fast unit tests, `plans check`, formatter) on each rebased branch as you go.
- **One batched heavy check:** run one authoritative heavy check (`nix flake check` or the full integration suite) on the stack tip or on a throwaway integration merge of the rebased branches.
- **Plumbing exception:** always run a standalone full check for any PR touching build or flake plumbing or lockfiles (`flake.nix`, `Cargo.toml`, `*.lock`, or Nix modules) so dependency or build-graph regressions stay isolated.
