# Repository activity per user

Query what one user did on a repository since a timestamp using `git-marshal activity` (or `scripts/github-repo-activity.sh`), never the GitHub Events API:

```bash
git-marshal activity [--repo <owner/repo>] --user <login> --since <rfc3339> [--json]
```

## Why endpoints of record instead of the Events API

The Events API (`repos/{r}/events`) is a notification feed capped at 90 days / 300 events, lags by minutes to hours, credits merges to PR authors instead of `merged_by`, and drops `PushEvent` entries.

`git-marshal activity` merges records from the authoritative endpoints:

- `repos/{r}/issues?state=all&since=` (bounds updated issues/PRs)
- `repos/{r}/issues/comments?since=` and `repos/{r}/pulls/comments?since=` (issue and inline diff comments)
- `repos/{r}/pulls/{n}/reviews` (reviews)
- `repos/{r}/pulls/{n}` (`merged_by`)
- `repos/{r}/issues/{n}/timeline` (close/reopen/retitle actors)
- `repos/{r}/activity?actor=` + `compare/{before}...{after}` + `commits/{sha}/pulls` (push times, pushed commits, direct vs PR)

Note: commit date is not push time.
When `repos/{r}/activity` fails and the tool falls back to `repos/{r}/commits`, widen `--since` by a day or two or verify with `git fetch origin && git log --remotes --author=<login-or-email> --since=<time> --format='%h %cI %s'`.
