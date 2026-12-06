# Claude Code harness notes

## Stale remote branch cleanup picker

When surveying unprotected stale remote branches during a branch-protection audit, ask with `AskUserQuestion` as a multi-select opening with `All` and `None` first (split across questions if needed to fit the option cap):

- **Question text** (fixed literal start): `Prune these stale remote branches in [owner/repo]?`
- **Option text** (one per branch, fixed literal start): `Delete remote branch [branch-name]`
