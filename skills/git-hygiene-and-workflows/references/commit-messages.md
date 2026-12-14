# Commit messages

## Format

- **Subject:** plain capitalized imperative mood without `type(scope): ` Conventional Commit prefixes, `<= 72` characters (aim for ~50), no trailing period.
  Write `Add multi-forge catalog schema`, never `feat(registry): add multi-forge catalog schema`.
  Readable domain prefixes like `Plan: create: ...` remain fine when a repository explicitly defines one, and external repositories that explicitly require Conventional Commits can opt in below.
- **Blank line** separating subject and body.
- **Body:** wrap prose at `72` columns (enforced by `git-marshal`, exempting code blocks, tables, URLs/unbreakable tokens, and trailers), explaining why rather than what, opening with enough context for a reader new to the repo, and naming files, commands, flags, environment variables, and code identifiers explicitly in backticks.
  `git-marshal sync` automatically unwraps soft-wrapped paragraphs when syncing the commit body to the GitHub PR description so the PR body flows naturally.
- **Delta framing:** state what is now true and why (`timeout: 30s → 60s`), never narration filler ("This commit…", "I/we", "As requested").
- **Skip the body** for self-explanatory typos, dependency bumps, or renames; always write one for breaking changes, security fixes, data migrations, and reverts.
- **Technical symptom, not customer:** omit customer names, emails, and pasted ticket text.
- **Code references:** plain `` `path:line` `` or `` `path:start-end` `` from repo root, never URLs (PR tooling links and pins them to the commit SHA).
- **Trailers:** credit goes in trailers (`Reported-by:`, `Co-authored-by:`, `Assisted-by: <harness>:<model>`).
  In Claude Code, the `git-skills-hooks` plugin's `Stop` and `SubagentStop` hooks (`scripts/record-model-usage.sh`) maintain a per-session output-token count file under `${GIT_MARSHAL_MODEL_COUNTS_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/git-marshal/model-counts}/<session_id>.json`.
  `git-marshal prepare-commit-msg` reads that count file and stamps an `Assisted-by: <harness>:<model>` trailer for every contributing model in descending output-token share order (ties broken alphabetically), leaving human commits untouched.

## Drift modes to cut

Aim for ≤4 body paragraphs (or 40–60 lines with `##` headings when justified).
Cut:

- **Diff paraphrase:** function/type signatures, file moves, default values already visible in `git show`.
- **Audit / alternatives walkthrough:** keep at most the one load-bearing ruled-out alternative.
- **Test inventory:** test filenames in the diff are the inventory; mention a test only if it guards a specific non-obvious regression.
- **While-here paragraphs:** fold secondary changes into a parenthetical clause or split the commit.
- **Cross-paragraph echo and sub-claim stacking:** state each why-point once.
- **Reference material:** put formats, schemas, and exit codes in docs in the same commit and name the doc section.

## GFM shaping for `git log` and PR rendering

- Synthesis first; detail follows.
- Enumerations of three or more parallel items use `-` lists wrapped at `72` columns (with hanging indentation for continuation lines, which `git-marshal sync` unwraps onto single lines in the PR description) and blank lines above and below.
- Comparisons use Markdown tables with one row per line and blank lines above and below.
- Wrap file paths, CLI flags, commands, environment variables, and code identifiers in backticks.
- To preserve `##` headings against git's comment stripping, commit with `git commit -F <file>` or `--cleanup=scissors`, then verify with `git log -1 --format=%B`.

## Conventional Commits (opt-in)

Default to plain capitalized imperative subjects without `type(scope): ` prefixes.
Apply Conventional Commits only in external repositories that explicitly require them (via contributor docs, commitlint/CI checks, or an established Conventional Commits `git log`); repo consistency wins over external standards.

- Format: `type(scope): subject` (lowercase subject unless the repo capitalizes it).
- Types: `feat`, `fix`, `docs`, `refactor`, `chore`, `test`, `perf`, `build`, `ci`, `style`, `revert`.
- Breaking changes: `!` before the colon (`feat(api)!: drop v1 routes`) and/or a `BREAKING CHANGE: <description>` footer.
- Tighten the summary rather than exceeding 72 characters.
