---
tier: standard
min-era: 2024
---

# Standard-tier worked examples and checklists

## Cutting commit-body drift

A change adding `extraFiles` to a Nix-flake API and four bats tests originally had 6 paragraphs (35 lines), repeating type signatures, weighing glob vs allowlist, opening a "While here" paragraph, and enumerating all four tests.
Cut to 3 paragraphs:

```text
Add extraFiles for loose top-level SKILL.md companions

The strict SKILL.md / references/ / scripts/ + extraDirs
whitelist silently dropped flat companion files that an upstream
SKILL.md cross-referenced from its source root, so wrappers
around collections like obra/superpowers produced installs where
every [see also X.md] link 404'd.

extraDirs can't close this gap — there's no directory to opt in
when the companions are flat. A shipAllToplevel boolean would be
lossy (flake.nix, flake.lock, .gitignore would slip in),
defeating the intentional whitelist posture.

extraFiles is plumbed through mkSkillFlake and mkAllSkillsFlake
(which also picks up extraDirs while here). The installPhase
runs extraFiles BEFORE the awk pass on SKILL.md, so a glob like
["*.md"] that legitimately matches SKILL.md doesn't clobber the
frontmatter-normalized canonical version — the one non-obvious
ordering decision in the change.
```

## `.gitignore` good vs bad compression

Good compression:

```gitignore
/packages/*/dist/
/packages/*/build/
__pycache__/
*.py[cod]
/logs/*.log
```

Bad over-broadening:

```gitignore
*build*
.env*
*
```

To ignore a family but keep one file, use negation (`dir/*` rather than `dir/` when a file inside must stay):

```gitignore
.env*
!.env.example
```

## Pre-commit checklist

1. Run `git status` and `git diff --stat`.
2. Stage only owned paths with `git add <paths>` (or `git add -p <paths>` / `git apply --cached <patch>` for mixed files).
3. Run `git diff --cached` and check for secrets, debug logging, and unrelated formatting churn.
4. Run fast checks (tests, lint, typecheck) on the staged change.
5. Write the commit message as `<what> so that <why>` and verify with `git log -1 --format=%B`.
