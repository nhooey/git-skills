# Public text privacy and canonical GitHub references

## Public text names nothing private

Files, commits, PR titles and bodies, issues, comments, release notes, and gists in a public repository must never name a private/internal repository, private config, or local home-directory paths (`/Users/...`, `/home/...`, `~/.config/...`).

1. **Check visibility live:** run `gh repo view <owner>/<repo> --json visibility --jq .visibility` on both target and mentioned repos (treat unreadable repos as private; never keep a static list).
   Treat a repository that is currently `private` while staged for future public release as private from the outside (never name it in already-public repositories until it actually becomes `public`), while authoring its own commits, documentation, and `LICENSE` public-clean from day one so flipping it public later requires no history rewrite.
2. **Describe generically instead:** "a system configuration", "the account's settings, managed elsewhere", or paths relative to repo root (including inside pasted logs).
3. **Scan before pushing to a public repo:**

```bash
gh repo list <owner> --visibility private --limit 1000 --json name --jq '.[].name'
git diff <base>...HEAD
git log --format=%B <base>..HEAD
```

4. **If already pushed:** stop and inform the user; edit public PR/issue text (noting GitHub keeps edit history) and ask before rewriting/force-pushing published commits.

## Canonical issue, PR, commit, and branch references

Always fetch titles and subjects verbatim (`gh pr view`, `gh issue view`, `git log -1 --format='%h "%s"'`); only truncate at a word boundary with `…`.

| Entity | Markdown / terminal reply form | Raw commit body form |
| --- | --- | --- |
| PR / Issue with status | `🟡 [owner/repo#N "title"](url)` | `owner/repo#N "title"` |
| Issue / PR (same repo) | `[#N "title"](url)` | `#N "title"` |
| Issue / PR (cross-repo) | `[owner/repo#N "title"](url)` | `owner/repo#N "title"` |
| Commit | `` [`short-sha` "subject"](url) `` | `short-sha "subject"` |
| Branch | in parentheses after its PR: `` [owner/repo#N "title"](url) (`branch`) `` | describe the work + branch if no PR exists |

Always place the status emoji outside the Markdown link (`🟡 [owner/repo#N "title"](url)`), with `owner/repo#N "title"` inside the link text, including in terminal output.
On GitHub surfaces where `#N` autolinks, still include `"title"` so readers do not have to hover.
Link only the first mention in a paragraph; repeat `#N "title"` on subsequent mentions rather than "it" or "the second PR".
When a reply already links a PR or issue inline with its status circle and link, do not repeat it in a separate `References` section (see [status-line-and-watcher.md](status-line-and-watcher.md)).
