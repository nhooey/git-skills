# PR status lines, tables, and background watcher

## Status line and References list

Single PR status line (no ANSI codes; status emoji outside the link, `owner/repo#N "title"` inside the link text, including in terminal output):

```markdown
<status> [owner/repo#N "title"](url)
```

For example: `🟡 [owner/repo#N "title"](url)`.

Status circles (recomputed from live state): 🟡 checks running, 🟢 checks passed/mergeable (or open issue), 🔴 check failed, 🟣 merged (or issue closed as completed), ⚪ draft or closed without merge (or issue closed as not planned).

- **References list:** include a `References` list of `<status> [owner/repo#N "title"](url)` (always cross-repo form, status emoji outside the link) only for PRs or issues mentioned in the reply by bare number or title without an inline status circle and link.
  Omit the `References` list altogether when every PR or issue in the reply is already linked inline with its status circle and link; never duplicate inline-linked items in a trailing `References` section.
- **Sets of PRs:** run `git-marshal status` rather than hand-formatting a table:

```bash
git-marshal status [--repo <owner/repo>] [--pr <num>] [--format line|markdown|json]
```

- **Comment reaction block** (2-space indent for URL, 4-space indent for 🗣 and 🤖; 🔲 outstanding, ✅ addressed):

```text
<pr-line>
  🔲|✅ <comment-url>
    🗣 <author> on <path>:<line> (or PR #<num>): <comment gist>
    🤖 <one-line summary of the agent's reaction>
```

## Background watcher (`git-marshal watch`)

After pushing to a branch with an open or imminent PR, arm the watcher without being asked:

```bash
git-marshal watch --pr <owner>/<repo>#<number> --comment "<PR title>" --quiet-initial --exit-on-event
```

- Putting `--pr` and `--comment` first keeps the PR identifier and title visible in truncated active-task lines while `--quiet-initial --exit-on-event` sit at the end (`--comment` is ignored at runtime and exists for process/task listings).
- Arm watchers only in the top-level main interactive session, never inside subagents (even when a hook reminds them); subagents report PR details to the main session, which owns watching, draft-on-revision cancel/re-arm, and forwarding merge or review-comment events back.
- Events emitted: `CHECK <name>: <conclusion>`, `COMMENT-<login>: <body>` (`COMMENT-SELF:` for the session user), `STATE <state> REVIEW <decision>`.
- Repeat `--pr <owner>/<repo>#<number>` to watch a set of PRs (across repositories) in one process; pass `--repo <owner/repo>` for bare PR numbers, `--interval <seconds>` or `--max-polls <n>` to override polling limits, and `--exit-on-event` to exit on the first emitted event for reactive harnesses that wake on task exit.
- Exits on `MERGED`, `CLOSED`, `--exit-on-event`, or `--max-polls` (default 60 at 30s).
- Re-arm on timeout with `--quiet-initial` so initial baseline events are suppressed while `MERGED`/`CLOSED` still emit.
- A CI-only watcher does not replace `git-marshal watch` (it misses comments and `MERGED`/`CLOSED`).
- Fine-grained tokens without Checks permission fall back automatically from `commits/<sha>/check-runs` (403) to `actions/runs?head_sha=<sha>`.

## Reactions per event

- **Check green / review approved:** surface 🟢.
- **Check red / changes requested:** inspect `gh run view <id> --log` or review, propose fix, surface 🔴.
- **`COMMENT-SELF`:** treat as a chat instruction; do the work locally and confirm with a comment block in chat—never reply on GitHub under the user's identity.
- **Comment from anyone else:** surface to user without acting.
- **Blocking label (`do-not-merge`, `needs-work`):** pause and wait for instruction.
- **External title/body/branch edit:** accept and re-fetch before destructive operations.

## Queuing an open PR for revision

When starting a non-trivial refactor, rewrite, or multi-step revision on an open ready-for-review PR, take it out of the ready-to-merge review queue before editing so reviewers do not merge mid-change, and stop watching it until the new revision lands:

1. Convert the PR to draft:

   ```bash
   gh pr ready --undo <num> --repo <owner>/<repo>
   ```

   If `gh pr ready --undo` fails with `Resource not accessible by personal access token` on an everyday `Contents: read-only` fine-grained PAT, elevate through `git-marshal auth exec --scope merge` (never grant `Contents: write` to the everyday token; see [gh-cli-gotchas.md](gh-cli-gotchas.md)):

   ```bash
   git-marshal auth exec --scope merge --reason "Convert <repo>#<num> to draft while revising" -- gh pr ready --undo <num> --repo <owner>/<repo>
   ```
2. Cancel the PR's active background `git-marshal watch` listener (or drop it from a multi-PR watcher set) so stale checks or comments on the superseded head do not wake the session during rework.
3. After the revised commit is force-pushed, verified, and re-synced with `git-marshal sync`, mark the PR ready for review (elevating with `git-marshal auth exec --scope merge` if `gh pr ready` fails with `Resource not accessible by personal access token`) and re-arm `git-marshal watch`:

   ```bash
   gh pr ready <num> --repo <owner>/<repo>
   ```

## On merge or close: ask once, save in preferences

Keys in `.agents/skills/github-workflow-pull-request-watcher.preferences.md`:

| Key | Action | Values |
| --- | --- | --- |
| `Delete local branch` | `git branch -d <branch>` (remove worktree first if needed; never `-D`) | `yes`, `no`, `ask` |
| `Delete remote branch` | `git push origin --delete <branch>` (skip if `git ls-remote` shows gone; treat missing ref as success) | `yes`, `no`, `ask` |
| `Update default branch` | `git checkout <default> && git pull --rebase origin <default>` (main checkout only, clean tree) | `yes`, `no`, `ask` |
| `On close without merge` | reopen, delete local+remote branch, or leave alone (save `reopen` only if explicitly requested as standing rule) | `reopen`, `delete branch`, `leave`, `ask` |

Commit the updated preferences file on its own and push only as the repo's push mode allows.
