# `gh` CLI gotchas

## 1. Body edits overwrite without conflict checking

`gh issue edit --body-file`, `gh pr edit --body-file`, and REST `PATCH` replace the entire body with no compare-and-swap precondition.
Use `git-marshal edit-body` before saving any shared issue or PR body:

```bash
gh api repos/<owner>/<repo>/issues/<num> --jq .body | tr -d '\r' > base.md
cp base.md new.md   # edit new.md
git-marshal edit-body --repo <owner>/<repo> --pr <num> --base-file base.md --new-file new.md
```

- Unchanged live body: PATCHes via REST and exits 0.
- Changed live body: prints diff, writes `new.md.merged` (marking conflicting adjacent checklist lines), saves nothing, exits 1, and prints the rerun command.
- For a single checkbox toggle, edit in the browser instead of resending the whole body.

## 2. `gh pr view --json` rejects unexposed fields

There is no `merged` field (use `state` or `mergedAt`) and no `reviewThreads` field (use REST `repos/<owner>/<repo>/pulls/<num>/comments`).
Validate the field list with stderr visible before arming a loop (`gh pr view <num> --json state,statusCheckRollup,comments 2>&1 | head -1`) so `2>/dev/null || echo '{}'` does not silently hide `Unknown JSON field`.

## 3. `gh pr edit` before 2.82.1 fails on Projects (classic)

Older `gh` builds query the sunset `projectCards` field and exit 1 without applying the edit.
Upgrade `gh`, or PATCH via REST with `-f` (raw string, not `-F` which coerces `true`/`false`/`null`/integers):

```bash
gh api --method PATCH "/repos/<owner>/<repo>/pulls/<num>" -f body="$(cat body.md)"
```

## 4. Self-approval blocked and stacked merge refusal

- GitHub rejects `gh pr review --approve` on your own PR; in solo workflows merge directly (`gh pr merge <num> --merge --delete-branch`).
- Stacked PRs refuse `gh pr merge`; merge them with `gh stack merge <num> --merge --yes` (note: a bare number matches a stack number before a PR number).

## 5. Renaming a branch closes open PRs whose head it is

`POST /repos/{owner}/{repo}/branches/{branch}/rename` closes every open PR whose head is `<branch>`.
Check `gh pr list --state open --head <old> --json number,title` first; if an open PR exists, push the new branch name, open a replacement PR with `git-marshal sync`, comment `Superseded by #<new-num>`, close the old PR, and delete the old remote branch.

## 6. `gh pr ready` and `gh pr ready --undo` require `Contents: write` on fine-grained PATs

`gh pr ready --undo` (`convertPullRequestToDraft`) and `gh pr ready` (`markPullRequestReadyForReview`) both fail with `GraphQL: Resource not accessible by personal access token` when run with an everyday fine-grained PAT that has `Contents: read-only`.
Never grant `Contents: write` to the everyday token; instead run either command under the elevated merge scope (which prompts for approval via the configured secret provider, such as 1Password):

```bash
git-marshal auth exec --scope merge --reason "Convert <repo>#<num> to draft while revising" -- gh pr ready --undo <num> --repo <owner>/<repo>
git-marshal auth exec --scope merge --reason "Mark <repo>#<num> ready for review" -- gh pr ready <num> --repo <owner>/<repo>
```

If no elevated scope is configured or approval is unavailable, surface the error to the user to toggle draft status in the UI rather than retrying with the everyday token.

## 7. Retiring GitHub repository rename redirects safely

GitHub keeps indefinite web and git redirects after a repository rename and provides no UI or API endpoint to delete them.
To retire a redirect permanently after verifying zero remaining references across active repositories, lockfiles, and configurations, create a throwaway empty private repository under the exact old name (which immediately supersedes the redirect) and then delete that throwaway repository; once deleted, the old URL returns `404` instead of reviving the redirect.
Before calling `gh repo delete <owner>/<old>`, always fetch the repository metadata and assert `full_name == "<owner>/<old>"`, `private == true`, `size == 0`, and `id != <target_id>` so a failed or skipped `gh repo create` can never follow the redirect and delete the renamed target repository.
