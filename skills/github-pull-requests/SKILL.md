---
name: github-pull-requests
description: Load for GitHub PRs, issues, stacks, status lines, watchers, repo activity, gh CLI, browser drafts, and public-text privacy.
tags: [workflow, style, team-stance]
---

# GitHub pull requests

PR lifecycle, commit-mirrored PR bodies, stacked PRs, status reporting, background watching, repo activity, and `gh` CLI gotchas.

## Core non-obvious policies

- **One commit per PR by default:** several commits require an allowed reason (`refactor-split`, `vendored-import`, `run-snapshot`, `subtree-import`) declared in a `Multi-commit: <reason>` trailer on the lead commit, with each commit building and passing on its own (pass `--allow-merge-commits` for subtree imports).
  Otherwise squash without `-i` (`git rebase --autosquash` or `git reset --soft $(git merge-base origin/<base> HEAD)`), write the message afresh, force-push with `--force-with-lease`, and re-sync.
- **PR mirrors its commit:** title = lead commit subject (`<= 72` chars, plain capitalized imperative, no `type(scope): ` prefixes), body = lead commit body plus the attribution footer inherited from `Assisted-by:` trailers; no `## Summary` or `## Test plan` template.
  Wrap file paths, CLI flags, commands, environment variables, and code identifiers in backticks, and wrap commit body prose at `72` columns (enforced by `git-marshal`, exempting code blocks, tables, URLs/unbreakable tokens, and trailers).
  Always open and re-sync PRs with `git-marshal sync` on `PATH` (passing `-C <dir>` when targeting another checkout), never `gh pr create --fill`, `gh pr edit --body`, or manual `gh api` body writes; `git-marshal sync` automatically unwraps soft-wrapped paragraphs when syncing the commit body to the GitHub PR description so the PR body flows naturally.
- **Safe body edits on shared issues/PRs:** `gh issue edit` and `gh pr edit` overwrite without conflict checking; use `git-marshal edit-body` to check and three-way merge before saving.
- **`gh` CLI traps:** `gh pr view --json` has no `merged` or `reviewThreads` field (use `state`/`mergedAt` and REST `pulls/<n>/comments`); use REST `PATCH` with `-f` (not `-F`) if `gh pr edit` hits Projects (classic) errors; GitHub blocks self-approval; renaming a branch closes open PRs whose head it is; `gh pr ready` and `gh pr ready --undo` need `Contents: write`, so elevate with `git-marshal auth exec --scope merge` instead of broadening the everyday read-only token; retiring a GitHub rename redirect by creating and deleting an empty private repo under the old name requires asserting `full_name`, `private == true`, `size == 0`, and `id != <target_id>` before calling `gh repo delete`.
- **Public text names nothing private:** check visibility with `gh repo view` before naming another repo in public text (including currently-private repos staged for future release, whose own history should still stay public-clean), and scan diffs, commits, and PR bodies for private repo names and `/Users/` or `/home/` paths before pushing.
- **Canonical labels:** name issues and PRs as `[owner/repo#N "title"](url)` (or `[#N "title"](url)` within the same repo), with any status emoji outside the link as `🟡 [owner/repo#N "title"](url)`, commits as `` [`sha` "subject"](url) ``, and branches only in parentheses after their PR; fetch titles rather than guessing.
- **Stacked PRs:** a PR based on another non-default branch belongs in a linked GitHub stack (`gh stack submit` / `gh stack link` in repos you control; merge a stack with a stack-merge wrapper such as `<cli> merge-stack` / `<cli> merge`, or `gh stack merge` directly, never `gh pr merge`; fork-only stacks use draft PRs + `Depends on #N` + `git rebase --update-refs`).
  Rewrite history only in the branch's own worktree and push at once with `--force-with-lease`; after the first push, merge the default branch in rather than rebasing onto it, and restack in each branch's own worktree.
- **Status lines and tables:** report a single PR as `<status> [owner/repo#N "title"](url)` (for example `🟡 [owner/repo#N "title"](url)`, with the 🟡/🟢/🔴/🟣/⚪ status emoji outside the link and `owner/repo#N "title"` inside the link text, including in terminal output), and run `git-marshal status` for sets of PRs.
  Only include a `References` list for PRs or issues mentioned by bare number or title without an inline status circle and link; omit it when every mentioned PR or issue is already linked inline with its status circle.
- **Background PR watcher:** after pushing to a branch with an open PR, arm `git-marshal watch --pr <owner>/<repo>#<number> --comment "<PR title>" --quiet-initial --exit-on-event` only in the top-level main interactive session, never inside subagents (subagents report the PR details to the main session instead); putting `--pr` and `--comment` first keeps the PR identifier and title visible in truncated active-task lines while `--quiet-initial --exit-on-event` sit at the end.
  Treat `COMMENT-SELF` as a chat instruction and never reply on GitHub under the user's identity.
- **Convert to draft on revision:** when starting a non-trivial refactor, rewrite, or multi-step revision on an open ready-for-review PR, convert it to draft (`gh pr ready --undo <num> --repo <owner>/<repo>`, elevating with `git-marshal auth exec --scope merge` if the everyday token lacks `Contents: write`) before editing so reviewers do not merge mid-change and it does not sit in the ready-to-merge review queue, and cancel its active background `git-marshal watch` listener.
  Mark it ready (`gh pr ready <num> --repo <owner>/<repo>`, also elevated via `git-marshal auth exec --scope merge` when needed) and re-arm `git-marshal watch` only after the revised commit is force-pushed, verified, and re-synced with `git-marshal sync`.
- **Repo activity:** query a user's activity with `git-marshal activity`, never the Events API.
- **Interactive drafting and change-sets:** prompt with the multi-select change-set picker after edits (respecting saved push mode), and draft outward-facing GitHub comments/issues in the browser's Preview tab for the user to send.

## Topic references

Load the relevant reference when working on that topic:

| Topic | Reference |
| --- | --- |
| Commit-mirrored PRs, `git-marshal render/sync/check`, single-commit policy | [references/mirrors-commit-and-single-commit.md](references/mirrors-commit-and-single-commit.md) |
| `gh` CLI traps, `git-marshal edit-body`, self-approval, branch rename recovery, `gh pr ready` / `--undo` permissions, redirect retirement | [references/gh-cli-gotchas.md](references/gh-cli-gotchas.md) |
| Public text privacy scan and canonical issue/PR/commit labels | [references/public-text-and-references.md](references/public-text-and-references.md) |
| Stacked PRs (`gh stack`, Graphite `gt`, fork-only `Depends on`) | [references/stacked-pull-requests.md](references/stacked-pull-requests.md) |
| PR status lines, `git-marshal status`, `git-marshal watch`, draft on revision, on-merge cleanup | [references/status-line-and-watcher.md](references/status-line-and-watcher.md) |
| Per-user repository activity via `git-marshal activity` | [references/repo-activity.md](references/repo-activity.md) |
| Change-set prompt rules and browser draft Preview workflow | [references/changeset-prompt-and-browser-draft.md](references/changeset-prompt-and-browser-draft.md) |

## Harness and tier companions

- Claude Code hooks plugin, `Monitor` tool, `AskUserQuestion` splits, Claude in Chrome drafting, and preferences loading: [harness/claude-code.md](harness/claude-code.md)
- Antigravity CLI background PR-set watcher (`run_command`, `--exit-on-event` re-arming, and auto-approval): [harness/antigravity.md](harness/antigravity.md)
- Worked examples of canonical labels, status lines, comment blocks, and branch-rename recovery for smaller models: [model-tiers/standard.md](model-tiers/standard.md)
