# Auto-delete merged branches and merge commits only

## Auto-delete merged branches

Enable GitHub's `delete_branch_on_merge` setting (deletes only merged same-repo PR head branches, never base branches or fork branches):

```bash
gh api -X PATCH "repos/<owner>/<repo>" -F delete_branch_on_merge=true
gh api "repos/<owner>/<repo>" --jq '.delete_branch_on_merge'   # → true
```

Use `-F` (typed boolean), not `-f` (string).

How it fits the local branch lifecycle:

- GitHub deletes the merged head branch and retargets pull requests stacked on it.
- `remote.origin.prune` (configured by the dev shell) drops the remote-tracking branch on fetch.
- `git-worktree-manager sweep` deletes the local branch once landed.
- A pull request closed without merging keeps its branch on GitHub, and `git-worktree-manager sweep` reports it as "upstream gone" only after someone deletes the branch on GitHub.

## Merge commits only (team stance)

Disable squash and rebase merges so every PR lands as an explicit merge commit (`git revert -m 1 <merge-sha>` reverts cleanly and branch commits survive for `git log --first-parent` and `git blame`):

```bash
gh api -X PATCH "repos/<owner>/<repo>" \
  -F allow_merge_commit=true \
  -F allow_squash_merge=false \
  -F allow_rebase_merge=false
```

Never add `{ "type": "required_linear_history" }` to the default-branch ruleset alongside this setting—the two are mutually exclusive.
