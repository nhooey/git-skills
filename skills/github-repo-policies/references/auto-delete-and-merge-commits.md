# Auto-delete merged branches and merge commits only

## Auto-delete merged branches

Enable GitHub's `delete_branch_on_merge` setting (deletes only merged same-repo PR head branches, never base branches or fork branches):

```bash
gh api -X PATCH "repos/<owner>/<repo>" -F delete_branch_on_merge=true
gh api "repos/<owner>/<repo>" --jq '.delete_branch_on_merge'   # → true
```

Use `-F` (typed boolean), not `-f` (string).

## Merge commits only (team stance)

Disable squash and rebase merges so every PR lands as an explicit merge commit (`git revert -m 1 <merge-sha>` reverts cleanly and branch commits survive for `git log --first-parent` and `git blame`):

```bash
gh api -X PATCH "repos/<owner>/<repo>" \
  -F allow_merge_commit=true \
  -F allow_squash_merge=false \
  -F allow_rebase_merge=false
```

Never add `{ "type": "required_linear_history" }` to the default-branch ruleset alongside this setting—the two are mutually exclusive.
