---
name: github-workflow-repo-activity
description: "List what one GitHub user did on one repository since a given time (comments, review comments, reviews, merges they performed, PRs and issues they opened, closed or retitled, commits they pushed directly to a branch or onto a PR, branches they created or deleted), merged into one time-sorted list. Run `git-marshal activity` (wrapped by `scripts/github-repo-activity.sh`). Use for \"what has <user> done on <repo> since <time>\", checking whether a maintainer replied, merged or reviewed, or catching up on a repo after time away. Don't use the GitHub Events API for this: it truncates, lags, misattributes merges and drops pushes."
tags: [workflow, reference]
allowed-tools:
  - Bash
  - Read
  - 'Bash(gh api *)'
---

# A user's activity on a GitHub repository

_Answer "what has this person done on this repo since then?" from the endpoints that are the record for each kind of activity, not from the Events API._

## The bundled script

`github-repo-activity.sh` is a thin shim in `scripts/` beside this `SKILL.md` (`~/.claude/skills/github-workflow-repo-activity/scripts/` for a user install) that delegates to `git-marshal activity`.
You can run `git-marshal activity` directly or invoke `github-repo-activity.sh` with the same flags.

## Run it

```bash
git-marshal activity [--repo <owner/repo>] --user <login> --since <rfc3339> [--json]
```

Example:

```bash
git-marshal activity --repo jlesquembre/clj-nix --user jlesquembre --since 2026-10-18T00:00:00Z
```

One line per event: time (UTC), kind, `#N "title"`, detail in parentheses, URL.
`--json` prints the same events as structured JSON.
`git-marshal activity --help` lists every option:

- `--repo <owner/repo>`: repository slug (defaults to `origin`).
- `--user <login>`: GitHub login to filter activity by.
- `--since <rfc3339>`: RFC 3339 lower-bound timestamp (for example `2026-10-18T00:00:00Z`).
- `--json`: emit JSON instead of plain text lines.

## Why each endpoint

| Activity          | Endpoint                                                  | Why this one                                                                                                                                       |
| ----------------- | --------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| what changed      | `repos/{r}/issues?state=all&since=`                        | Every issue and PR updated since, in one paginated call. A comment, review, close or merge bumps `updated_at`, so this bounds the per-item calls.   |
| comments          | `repos/{r}/issues/comments?since=`, `repos/{r}/pulls/comments?since=` | Repo-wide and filtered server-side by `updated_at`, so edits count too. Diff comments live only in the second.                        |
| reviews           | `repos/{r}/pulls/{n}/reviews`, per updated PR              | The only place a review's state and `submitted_at` are kept; no repo-wide reviews endpoint exists.                                                  |
| merges            | `repos/{r}/pulls/{n}`, per PR merged since                 | Only the single-PR object carries `merged_by`. The list endpoint, search and the Events API credit the PR's author instead.                         |
| close, reopen, retitle | `repos/{r}/issues/{n}/timeline`, per updated item     | The timeline names the `actor` of each state change; the issue object only says that it closed.                                                     |
| pushes            | `repos/{r}/activity?actor=`                                | Records each ref move with the time GitHub received it and the login that pushed, including branch creation, deletion and force-push.               |
| pushed commits    | `repos/{r}/compare/{before}...{after}`, per push           | The commits a push carried, from the push's own before and after SHAs.                                                                              |
| direct or via PR  | `repos/{r}/commits/{sha}/pulls`                            | Names the PR that carries a commit, so a commit with none is a direct push.                                                                         |

### Commit date is not push time

A commit's committer date is set on the author's machine when the commit is made.
A commit made Friday and pushed Sunday is dated Friday, so `repos/{r}/commits?since=Saturday` never shows it.
The script takes push times from `repos/{r}/activity` instead, which any reader of the repo can query.

When that endpoint fails, the script falls back to `repos/{r}/commits?sha=<branch>&author=&since=` on every branch, lists commits at their commit date, and prints a `note:` saying so.
Under the fallback, widen `--since` by a day or two, or check against `git log` on a freshly fetched remote:

```bash
git fetch origin && git log --remotes --author=<login-or-email> --since=<time> --format='%h %cI %s'
```

### Why not the Events API

`repos/{r}/events` and `users/{u}/events` are a notification feed, not a record:

- They keep at most 90 days and 300 events, so a busy repo loses events inside the window.
- Events arrive minutes to hours late.
- A merge shows up as a `PullRequestEvent` closed by the PR's author, not the person who merged it.
- It has been seen to drop a `PushEvent` outright.

## Checking it works

The shim's tests are in the git-skills repository, in `tests/github-workflow-repo-activity/`, not in the installed skill.
In that repository's dev shell (`nix develop`):

```bash
git-skills test github-workflow-repo-activity
```


## When to apply

- The user asks what someone has done on a repo, or whether a maintainer has replied, reviewed or merged since a given time.
- Catching up on a repo after time away, before replying on it.
- Any time you'd otherwise chain `gh api` calls per PR or reach for `events`.
