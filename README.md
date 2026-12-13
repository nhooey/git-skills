# git-skills

A collection of opinionated [Agent Skills](https://www.anthropic.com/engineering/agent-skills) for Git and GitHub workflows, compatible with Claude Code, Codex, Gemini CLI, Cursor, and the `npx skills` / `gh skill` CLIs.

Three router skills group local git rules, GitHub pull request workflows, and GitHub repository policies, each with topic files under `references/`, harness-specific mechanics under `harness/`, and optional smaller-model examples under `model-tiers/`:

- [`git-hygiene-and-workflows`](skills/git-hygiene-and-workflows) — local git hygiene and interactive workflows: avoiding sweeping operations, branch naming, commit message format and Conventional Commits, `.gitignore` anchoring, SSH remotes, timeless tracked files, safe force-pushing, inspecting staged diffs, curating unpushed history, push-mode selection, worktree lifecycle, and retiring landed branches.
- [`github-pull-requests`](skills/github-pull-requests) — GitHub PR discipline and lifecycle: single-commit and commit-mirrored PRs via `git-marshal`, `gh` CLI gotchas and optimistic-concurrency body edits, public-text privacy and canonical issue/PR/commit references, stacked PRs (`gh stack`, Graphite, forks), status lines and tables, background PR watching, per-user repository activity, change-set prompts, and browser draft previews.
- [`github-repo-policies`](skills/github-repo-policies) — one-time GitHub repository setup and audit: Rulesets API default-branch protection, auto-delete merged branches, `.github/CODEOWNERS` with code-owner review, merge commits only, and local-only `nix flake check` (no hosted CI).

## CC Safety Net rulebooks

Three [CC Safety Net](https://github.com/kenryu42/claude-code-safety-net) rulebooks enforce named-path git discipline and commit-mirrored pull request bodies on top of CC Safety Net's built-in rules:

- [`.cc-safety-net/rules/git-avoid-sweeping-operations/rulebook.json`](.cc-safety-net/rules/git-avoid-sweeping-operations/rulebook.json) blocks subcommand-plus-flag sweeps and worktree-lifecycle bypasses (`git add -A`, `git commit -a`, `git push --all`, `--no-verify`, `git worktree unlock`, `git update-ref -d`/`--stdin`, `git gc --prune=now`, and `git reflog expire`).
  It uses rulebook format 1, which expands combined short options (`git commit -anm x`) and sees past global options (`git -C <dir> add -A`), complementing CC Safety Net's built-in git rules (`branch -D`, `worktree remove --force`, `push --delete`).
- [`.cc-safety-net/rules/git-avoid-sweeping-operations-with-exclusions/rulebook.json`](.cc-safety-net/rules/git-avoid-sweeping-operations-with-exclusions/rulebook.json) blocks bare `git stash`, `git config --global` writes, `git prune`, and `git-worktree-manager` / `worktrees release --worktree`.
  These rules need `command_path` or `exclude_args`, so this rulebook uses format 2.
  Format 2 does not see past `git -C <dir>`, so `git -C repo stash` and `git -C repo prune` are not caught.
- [`.cc-safety-net/rules/github-pr-body-via-git-marshal/rulebook.json`](.cc-safety-net/rules/github-pr-body-via-git-marshal/rulebook.json) blocks raw `gh pr create` body/fill flags (`--body`, `-b`, `--body-file`, `-F`, `--fill`, `--fill-first`) and raw `gh pr edit` body flags (`--body`, `-b`, `--body-file`, `-F`), redirecting to `git-marshal sync` and `git-marshal edit-body`.
  It uses format 2 to match two-level `gh pr <subcommand>` paths and complements the `git-skills-hooks` PreToolUse write guard.

Run their test fixtures with `cc-safety-net rule verify`.
The dev shell does not provide `cc-safety-net`, and `nix flake check` does not run `cc-safety-net rule verify`.

```bash
cc-safety-net rule add nhooey/git-skills --only git-avoid-sweeping-operations git-avoid-sweeping-operations-with-exclusions github-pr-body-via-git-marshal --global
```

## Install

```sh
# via npx — installs all skills
npx skills add nhooey/git-skills

# via gh CLI extension
gh skill install nhooey/git-skills

# manually
git clone https://github.com/nhooey/git-skills.git
cp -r git-skills/skills/* ~/.claude/skills/
```

### Install via Nix flake

The top-level flake aggregates every skill; each skill directory is *also* its own flake, so you can install one without pulling the others.

The default `nix run` is a **read-only preview** — it lists what would be installed and where, without touching your filesystem.
To actually install, use the explicit `#install` app.
Every app needs `--scope`:

- `--scope=personal` — `~/.claude/skills/`
- `--scope=project` — `<project-root>/.claude/skills/`, where the project root is the nearest ancestor of the current directory holding `.git/` or `flake.nix`
- `--scope=custom --root=<path>` — `<path>`

```sh
# Preview what would be installed (no side effects)
nix run github:nhooey/git-skills -- --scope=personal
nix run 'github:nhooey/git-skills?dir=skills/git-hygiene-and-workflows' -- --scope=personal

# Actually install
nix run github:nhooey/git-skills#install -- --scope=personal                               # all skills
nix run github:nhooey/git-skills#install -- --scope=personal git-hygiene-and-workflows     # just one
nix run 'github:nhooey/git-skills?dir=skills/git-hygiene-and-workflows#install' -- --scope=personal

# Or build a derivation containing the skill files (no install side-effect)
nix build github:nhooey/git-skills#agent-skill-nhooey-git-hygiene-and-workflows  # one skill
nix build github:nhooey/git-skills#agent-skills-nhooey-git-all                   # a pack (see below)
```

The installer links each skill into the target directory as a symlink to its store path and registers a per-user GC root so `nix-store --gc` keeps it.
With `--profile` it installs each skill into your Nix profile with `nix profile install` and links to `~/.nix-profile/share/claude-skills/` instead.
Pass `--help` to any app for its full options.

The flake's other apps take the same `--scope`:

| App | Does |
| --- | --- |
| `reconcile` | Installs or refreshes every skill in the flake and removes managed skills that are not in it. |
| `uninstall` | Removes the named skills, or every skill in the flake with no names. |
| `reap` | Removes managed skills whose store paths have been garbage-collected, and orphan GC roots. |
| `purge` | Removes every skill any `agent-skills-nix` installer put in the target directory (`--dry-run` lists them first). |

`flake.reconcileScript.<system>` is the `reconcile` command line at `--scope=project`, for another flake's dev shell to run.

Each per-skill package produces `$out/share/claude-skills/<name>/` containing `SKILL.md` and the skill's bundled `references/`, `scripts/`, `harness/`, and `model-tiers/` directories, so you can wire skills into a Home Manager module or NixOS configuration without using the installer.

## Starter packs

Curated subsets exposed as flake packages.
Build a pack the same way as a single skill.
There is no package holding every skill; the `#install` app installs them all.

| Pack | Contents | Why |
| --- | --- | --- |
| `agent-skills-nhooey-git-all` | `git-hygiene-and-workflows` | Everything local. |
| `agent-skills-nhooey-git-hygiene` | `git-hygiene-and-workflows` | Local git hygiene and workflow rules. |
| `agent-skills-nhooey-git-workflow` | `git-hygiene-and-workflows` | Local git interactive procedures and tidying. |
| `agent-skills-nhooey-github-all` | `github-pull-requests`, `github-repo-policies` | Everything GitHub. |
| `agent-skills-nhooey-github-hygiene` | `github-pull-requests` | PR discipline, issue/PR references, privacy scans, and `gh` CLI gotchas. |
| `agent-skills-nhooey-github-policy` | `github-repo-policies` | Branch rulesets, auto-delete, CODEOWNERS, merge-commits-only, and no hosted CI. |
| `agent-skills-nhooey-github-workflow` | `github-pull-requests` | PR lifecycle, stacks, status lines, watchers, browser drafting, and repo activity. |

```sh
nix build github:nhooey/git-skills#agent-skills-nhooey-git-all
```

## Hooks plugin

The skills' Claude Code hooks ship as one hooks-only plugin, `git-skills-hooks`, built by the flake package `hooks-plugin`.
A plugin hook runs in every session and inside subagents, whether or not its skill is loaded.

| Hook | Event | Skill | Does |
| --- | --- | --- | --- |
| `git-guard.sh` | `PreToolUse` on `Bash\|run_command` | `github-pull-requests` | Delegates `gh pr`, `gh api`, and `git push`/`switch`/`checkout`/`restore`/`branch`/`worktree` calls to `git-marshal guard` for PR write, push-mode, noise-commit, restore, and branch-name checks. `- Write guard: off\|remind\|block` (`deny` legacy alias) configures the mode. |
| `inspect-staged-diff.sh` | `PreToolUse` on `Bash\|run_command` | `git-hygiene-and-workflows` | Scans staged added lines before `git commit` for leftover debug logging (`console.log`, `debugger;`, `binding.pry`, `dbg!`, `var_dump`, `breakpoint()`). `- Inspect staged diff: off\|remind\|block` (`deny` legacy alias) configures the mode (default `remind`). |
| `pull-request-sync-check.sh` | `PostToolUse` on `Bash\|run_command` | `github-pull-requests` | After a successful `git push`, re-syncs the branch's open PR from its commits with `git-marshal sync` (linking stacked PRs as needed) and reminds the session once to arm `git-marshal watch`; also reminds after `git-marshal sync` (or `<cli> pr sync`) and `nix-flake-bump-cascade run` (or `<cli> bump run`) when PRs are opened; after `git commit --amend`, flags drift with `git-marshal check`. |

```sh
nix build github:nhooey/git-skills#hooks-plugin
```

The plugin's manifest and `hooks/hooks.json` live in [`plugin/`](plugin), not at the repository root, so the plugin does not load `skills/` a second time under a namespaced name.
Each hook script stays in its skill's `scripts/`, where the skill documents it and the checks test it.

To add a skill's hook:

1. Add the script's path to `hookScripts` in `flake.nix`; the package copies it into the plugin's `scripts/`.
2. Add its entry to `plugin/hooks/hooks.json`, running it as `bash "${CLAUDE_PLUGIN_ROOT}/scripts/<name>"`: a store file has no executable bit to rely on.
3. Keep it fast: every session runs it on every matching tool call, so it exits at once, in well under 50 ms, when the call is not one it acts on.
   `nix flake check` checks `hooks.json` and runs each `Bash` hook on a command it should ignore.
4. Give a blocking hook (one that denies or asks) a setting that turns it down to a reminder or off, read from its preferences file.

[agent-plugins-nixpkgs](https://github.com/nhooey/agent-plugins-nixpkgs) takes this repository as an input and passes `hooks-plugin` through.
To install it, add that package to `services.agent-plugins.plugins` in a nix-darwin configuration, which lists it in a marketplace in the store and enables it in managed settings.
Do not also wire its hooks into `settings.json`: they would run twice.

## Skills in this repo

| Name | Tags | Topics |
| --- | --- | --- |
| [git-hygiene-and-workflows](skills/git-hygiene-and-workflows) | workflow, safety, style | Avoiding sweeping operations, branch naming, commit message format, Conventional Commits, `.gitignore`, SSH remotes, no history in tracked files, safe force-pushing (`pre-push` hook), inspecting staged diffs, curating unpushed commits, push workflow mode, worktree lifecycle, and retiring landed branches (`git-worktree-manager`). |
| [github-pull-requests](skills/github-pull-requests) | workflow, style, team-stance | Single-commit and commit-mirrored PRs (`git-marshal`), `gh` CLI gotchas and safe body edits, public-text privacy scans, canonical issue/PR/commit references, stacked PRs (`gh stack`, Graphite, forks), PR status lines and tables, background PR watcher, per-user repository activity, change-set prompts, and browser draft previews. |
| [github-repo-policies](skills/github-repo-policies) | setup, safety, team-stance | Rulesets API default-branch protection, auto-delete merged branches, `.github/CODEOWNERS` with code-owner review, merge commits only, and local-only `nix flake check` (no hosted CI). |

## Tag vocabulary

Each skill carries 1–3 tags in its frontmatter:

| Tag | Means |
| --- | --- |
| `agent` | Only meaningful when an LLM/agent is driving. |
| `workflow` | Multi-step procedure or state machine; tells you *when* to do things. |
| `interactive` | Will pop a picker / prompt the user mid-task. |
| `setup` | One-time configuration (vs. per-action behavior). |
| `reference` | Passive lookup material; no behavior change on load. |
| `safety` | Guards against irreversible / destructive mistakes. |
| `style` | Convention or aesthetics; near-universally-good practice. |
| `team-stance` | A real opinion where another team might legitimately choose differently. |

## Adding a new skill

Each skill lives in its own folder under `skills/`, named with `lowercase-with-hyphens` under the `git-` or `github-` prefix.
The folder must contain a `SKILL.md` whose YAML frontmatter `name` field matches the folder name, with a single-line `description` and `tags` from the vocabulary above.

```
skills/
└── my-skill/
    ├── SKILL.md          # required — frontmatter + router instructions
    ├── references/       # optional — topic reference docs
    ├── harness/          # optional — harness-specific companion docs
    ├── model-tiers/            # optional — smaller-model worked examples
    ├── scripts/          # optional — bundled scripts and hooks
    ├── flake.nix         # optional — for standalone installation
    └── flake.lock        # optional — pinned inputs
```

In the dev shell (`nix develop`), `git-skills lint` checks these rules and `git-skills test [SKILL...]` runs the skills' tests, which live in `tests/<skill>/` rather than in the skill's folder; `menu` lists every dev-shell command.
