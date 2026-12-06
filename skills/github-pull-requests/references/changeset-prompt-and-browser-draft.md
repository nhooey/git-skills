# Change-set prompt and browser draft preview

## Change-set prompt

After finishing a change-set in the working tree, let the user choose from a multi-select prompt instead of deciding on your own whether to stage, commit, amend, push, or follow up on the PR.

- **Options (in order):** `Stage`, `Commit`, `Amend`, `Push`, `Force`, `Open Pull Request`, `Re-derive PR name + title`, `Monitor + react`.
- **Mutually exclusive pairs:** `Commit`/`Amend`, `Push`/`Force`, and `Open Pull Request`/`Re-derive PR name + title`; ask if both in a pair are checked.
- **Interaction with push mode:**
  - Mode 1 or Mode 2 saved, normal state: omit Push/Force (and omit Open Pull Request unless the saved on-branch answer is to ask) and apply the saved mode.
  - Mode 3 or no mode saved, or push needs `Force`, or anomalous state (on main in Mode 2, detached HEAD, mid-rebase): ask Push/Force too.
- **Pre-selection:** pre-select the user's last answer within the session; on the first ask, pre-select by context (new branch: Stage + Commit + Push + Open PR + Monitor; refining existing PR: Stage + Amend + Force + Re-derive + Monitor; trivial doc edit with no PR: Stage + Commit + Push).

## Browser draft preview

Draft outward-facing GitHub text (new PR or issue when user wants rendered preview, comment, review reply, or body/comment edit) in the user's browser so the user inspects GitHub's **Preview** tab and clicks submit themselves.
For a commit-mirrored PR, `git-marshal sync` remains the default unless the user wants to inspect or adjust rendered text first.

| Draft | URL | Editor |
| --- | --- | --- |
| New PR | `https://github.com/{owner}/{repo}/compare/{base}...{head}?expand=1` | title + description |
| Issue / PR comment | issue or PR page | "Add a comment" |
| Review thread reply | PR Files changed / Conversation | thread "Reply" box |
| Edit PR body / comment | issue or PR page | `…` menu → Edit |
| New issue | `https://github.com/{owner}/{repo}/issues/new` | title + description |

Fill editors by typing, never via URL query parameters.
Switch to **Preview**, verify tables, code fences, and `owner/repo#N` links, highlight the draft, bring the tab to the front, and hand over to the user to send; never click any submit, close, approve, or request-changes button.
