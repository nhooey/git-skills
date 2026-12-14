---
tier: standard
min-era: 2024
---

# Standard-tier worked examples and checklists

## Canonical issue, PR, commit, and branch labels

Same repo:

- Bad: `Merged #206 and rebased #208 on top. #208 still fails CI.`
- Good: `Merged [#206 "Fix new_project.bats on macOS…"](https://github.com/acme/scaffold/pull/206) and rebased [#208 "Add a --dry-run flag to new_project"](https://github.com/acme/scaffold/pull/208) on top of it.`

Cross-repo:

- Good: `Blocked on [bats-core/bats-core#4512 "cp -r fails on macOS when the target exists"](https://github.com/bats-core/bats-core/issues/4512).`

Commit:

- Good: ``The regression came in with [`8127188` "Copy paths with cp -R on macOS"](https://github.com/acme/scaffold/commit/8127188).``

Branch (in parentheses after its PR):

- Good: ``Pushed a fix to [#206 "Fix new_project.bats on macOS…"](https://github.com/acme/scaffold/pull/206) (`up/22-bats-copy-path-macos`).``

## Status line, References list, and comment block

References list (only for PRs or issues mentioned without an inline status circle and link; omit when every mentioned item is already linked inline):

```markdown
- 🔴 [jlesquembre/clj-nix#181 "Update babashka version"](https://github.com/jlesquembre/clj-nix/pull/181)
```

Single PR status line (status emoji outside the link, `owner/repo#N "title"` inside the link text, including in terminal output):

```markdown
🟢 [owner/repo#123 "Document the agent PR lifecycle"](https://github.com/owner/repo/pull/123)
```

Comment reaction block (2-space indent for URL, 4-space indent for 🗣 and 🤖):

```markdown
🟢 [owner/repo#123 "Document the agent PR lifecycle"](https://github.com/owner/repo/pull/123)
  ✅ https://github.com/owner/repo/pull/123#discussion_r987654
    🗣 alice on src/main.rs:42: Check for empty input before indexing
    🤖 Added empty-slice guard and unit test
```

## Renaming a branch with an open PR

Because renaming a branch closes open PRs whose head it is:

```bash
gh pr view <num> --json title,body,baseRefName > pr.json
git branch -m <old> <new>
git push -u origin <new>
git-marshal sync --base "$(jq -r .baseRefName pr.json)" --head <new>
gh pr comment <old-num> --body "Superseded by #<new-num> after renaming the branch from \`<old>\` to \`<new>\`."
gh pr close <old-num>
git push origin --delete <old>
```
