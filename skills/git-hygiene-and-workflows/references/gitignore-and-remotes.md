# `.gitignore` and SSH remotes

## Project `.gitignore`

- **Anchor single-location paths** with a leading `/` (`/build/`, `/dist/`); drop the leading slash only for patterns meant to match at any depth (`node_modules/`, `__pycache__/`, `*.log`).
- **Keep personal/editor droppings out of project `.gitignore`:** `.idea/`, `.vscode/`, `.DS_Store`, `*.swp`, `Thumbs.db` belong in the user's global excludes file (`$XDG_CONFIG_HOME/git/ignore`, `~/.config/git/ignore`, or `core.excludesFile`).
  Propose those patterns to the user instead of editing global config directly.
  Exception: checked-in shared project editor config is tracked, not ignored.
- **Compress without over-broadening:** constrain by directory or extension (`/logs/*.log`, not `*log*`).
  Use negation (`dir/*` + `!dir/keep`) when keeping one file in an ignored family, since git cannot re-include files inside an ignored parent directory.
  Verify broad patterns with `git status --ignored` or `git check-ignore -v <path>`.

## SSH remotes

Prefer `git@github.com:<owner>/<repo>.git` over HTTPS when cloning or adding remotes so pushes use `ssh-agent` without repeated credential prompts.

- Switch an existing remote: `git remote set-url origin git@github.com:<owner>/<repo>.git` and verify with `git remote -v`.
- `gh repo clone` and `gh repo create --source=. --push` default to `https` unless `gh config set git_protocol ssh` is set (ask before changing global `gh` config); pass SSH URLs or run `set-url` afterward.
- If port 22 is blocked, try SSH over port 443 (`ssh.github.com:443`) before falling back to HTTPS.
- HTTPS is warranted only when SSH is unsupported or in ephemeral CI/Codespace environments (prefer OIDC/`gh auth` over long-lived PATs).
