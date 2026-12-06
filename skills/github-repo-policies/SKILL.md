---
name: github-repo-policies
description: Configure or audit GitHub default-branch rulesets, auto-delete branches, CODEOWNERS, merge-commits-only, and no-hosted-CI policies.
tags: [setup, safety, team-stance]
---

# GitHub repository policies

One-time GitHub repository setup and audit rules.

## Core non-obvious policies

- **Protect the default branch via the Rulesets API:** target `~DEFAULT_BRANCH`, require PRs, block force-pushes (`non_fast_forward`) and deletion (`deletion`), and leave `"bypass_actors": []` so admins are held to the rules; add named `required_status_checks` with `strict_required_status_checks_policy: true` only when hosted CI reports checks.
- **Auto-delete merged branches:** enable `delete_branch_on_merge=true` via `gh api -X PATCH` using `-F` (typed boolean, not `-f`).
- **Merge commits only (team stance):** set `allow_merge_commit=true`, `allow_squash_merge=false`, `allow_rebase_merge=false` with `-F`; never add `required_linear_history` to the branch ruleset alongside this setting.
- **CODEOWNERS (multi-contributor repos):** define `.github/CODEOWNERS` (default `*` first, last match wins, no `!` negation or `[ ]` ranges, every owner needs write access), verify via `repos/<owner>/<repo>/codeowners/errors`, and `PUT` the ruleset preserving existing rules with all five required `pull_request` parameters.
- **No hosted CI (team stance):** commit no `.github/workflows/`, `garnix.yaml`, or other hosted CI config; put all checks in the flake's `checks`, run `nix flake check` locally before pushing, omit `required_status_checks` from the ruleset, and expect zero check runs on PRs (CI-benchmark repos exempt).

## Topic references

Load the relevant reference when configuring or auditing a repository:

| Topic | Reference |
| --- | --- |
| Default-branch Rulesets API JSON, verification, stale remote branch cleanup | [references/protect-default-branch.md](references/protect-default-branch.md) |
| Auto-delete merged branches and merge-commits-only settings | [references/auto-delete-and-merge-commits.md](references/auto-delete-and-merge-commits.md) |
| `.github/CODEOWNERS` and `require_code_owner_review` ruleset update | [references/codeowners.md](references/codeowners.md) |
| Local-only `nix flake check` and no-hosted-CI policy | [references/no-hosted-ci.md](references/no-hosted-ci.md) |

## Harness companion

- Claude Code stale-branch cleanup picker: [harness/claude-code.md](harness/claude-code.md)
