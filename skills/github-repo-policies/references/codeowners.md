# Code owners

Map paths to required reviewers in `.github/CODEOWNERS` for multi-contributor repositories:

```text
*       @owner
/docs/  @docs-team
/api/   @backend-team @owner
*.tf    @infra-team
```

- Default `*` goes first (last matching pattern wins).
- `!` negation and `[ ]` ranges are not supported.
- All owners for a pattern go on one line, and every user or team needs explicit write access.

## Require code-owner review in the ruleset

Because `PUT` replaces the ruleset's entire `rules` array, read the existing rules and update the `pull_request` rule with all five required parameters:

```bash
RULESET_ID=$(gh api "repos/<owner>/<repo>/rulesets" \
  --jq '.[] | select(.name=="protect-default-branch") | .id')

gh api "repos/<owner>/<repo>/rulesets/$RULESET_ID" --jq '{rules: [.rules[] |
  if .type == "pull_request" then
    .parameters = ({dismiss_stale_reviews_on_push: false,
                    require_last_push_approval: false,
                    required_review_thread_resolution: false}
                   + (.parameters // {}))
    | .parameters.require_code_owner_review = true
    | .parameters.required_approving_review_count |= ([., 1] | max)
  else . end]}' |
  gh api -X PUT "repos/<owner>/<repo>/rulesets/$RULESET_ID" --input -
```

Verify `.github/CODEOWNERS`:

```bash
gh api "repos/<owner>/<repo>/codeowners/errors"   # → empty errors array
```
