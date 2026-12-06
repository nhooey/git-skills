# Branch naming

Name branches as short, descriptive, dash-separated, autocomplete-friendly phrases (3–6 words), such as `rate-limit-cache-eviction`.

## Rules

- **Descriptive and dash-separated:** avoid cryptic abbreviations (`fix-rl`, `wip`), underscores, or camelCase.
- **Autocomplete-friendly:** check `git branch -a` and pick a leading word that disambiguates from existing branches in 1–2 characters.
- **Avoid:** leading dates (`2026-04-...`), bare ticket numbers (`JIRA-1234` without a topic word), and counter suffixes (`tmp-3`, `wip2`).
- **Renames lead with the new name:** name a branch for a rename (or downstream lock bump following a rename) after the new name, not the outgoing one, since the branch name lives in `git log --first-parent`.
- **Check before opening a PR:** rename any generic or opaque branch before the PR lands.
