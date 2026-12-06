# Protect the default branch

Use the Rulesets API (not legacy branch protection) to require PRs, block force-pushes and deletions, and hold admins to the same rules.

## Apply with `gh api`

```bash
gh api -X POST "repos/<owner>/<repo>/rulesets" \
  --input - <<'JSON'
{
  "name": "protect-default-branch",
  "target": "branch",
  "enforcement": "active",
  "conditions": {
    "ref_name": {
      "include": ["~DEFAULT_BRANCH"],
      "exclude": []
    }
  },
  "bypass_actors": [],
  "rules": [
    { "type": "pull_request" },
    { "type": "required_status_checks",
      "parameters": {
        "strict_required_status_checks_policy": true,
        "required_status_checks": [
          { "context": "ci" }
        ]
      }
    },
    { "type": "non_fast_forward" },
    { "type": "deletion" }
  ]
}
JSON
```

- `~DEFAULT_BRANCH` tracks default branch renames (`master` → `main`).
- `"bypass_actors": []` enforces rules on admins too.
- Omit `required_status_checks` when the repo has no hosted CI (see [no-hosted-ci.md](no-hosted-ci.md)).

## Verify

```bash
gh ruleset list --repo <owner>/<repo>
gh ruleset check --default --repo <owner>/<repo>
```

## Auditing an existing unprotected repo

1. Run `git fetch --prune` locally.
2. List unprotected remote branches: `gh api "repos/<owner>/<repo>/branches?protected=false&per_page=100" --jq '.[].name' | head -50`.
3. Ask the user before deleting any stale remote branches (some teams keep release branches).
4. Announce that direct pushes to the default branch are now blocked.
