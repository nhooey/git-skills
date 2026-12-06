# No history in tracked files

Every file tracked in git states what is true now; how it got there belongs in the commit message.

## Scope

Applies to source comments, docstrings, READMEs, docs, help text, `SKILL.md`, `AGENTS.md`, `CLAUDE.md`, active plans, config comments, and scripts.

## Leave out

- Version notes ("added in v3.2", "new since the refactor").
- Past states ("this used to do X", "previously 30s, now 60s").
- Migration TODOs tied to past events ("TODO remove after migration").
- Dated rulings tables and verbal provenance ("per Alice in standup").

## Keep

Reasons a reader needs to apply a rule or avoid breaking an invariant, written as timeless constraints:

- Keep: "Retries cap at 5 because upstream rate-limits at 6 a minute."
- Drop: "Raised retries to 5 after the March outage."

If a line needs a pointer to history, leave a brief pointer (`// see git blame for rationale`) rather than narrating the history.

## Exemptions

Files whose purpose is historical record: `CHANGELOG.md`, release notes, ADRs, decision logs, user migration guides, and archived completed plans.
