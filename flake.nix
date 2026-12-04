{
  description = "git-skills: Claude Code skills marketplace as a Nix flake (git hygiene, GitHub repo settings, agent PR lifecycle)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    systems.url = "github:nix-systems/default";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Read only for `lib.mkClaudePlugin`, which builds `hooks-plugin`. A
    # plain source, not a flake: agent-plugins-nixpkgs takes this repository
    # as an input to pass `hooks-plugin` through, and a flake input here
    # would make the two lock files nest each other at every update.
    agent-plugins-nixpkgs = {
      url = "github:nhooey/agent-plugins-nixpkgs";
      flake = false;
    };
    # `agent-skills-nix` is the builder library, not a skill — it turns skill
    # directories into installable flakes and aggregates them, and also exports
    # `flakeModules.devshellSkills` (which bundles numtide/devshell), so this
    # flake needs no `devshell` input of its own.
    agent-skills-nix = {
      url = "github:nhooey/agent-skills-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    document-skills = {
      url = "github:nhooey/document-skills";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        systems.follows = "systems";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        agent-skills-nix.follows = "agent-skills-nix";
      };
    };
    git-marshal = {
      url = "github:nhooey/git-marshal";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-worktree-manager = {
      url = "github:nhooey/git-worktree-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      flake-parts,
      agent-skills-nix,
      ...
    }@inputs:
    let
      # The skills this repo outputs: every skill under ./skills built into
      # per-skill packages (consumed by `packs`/`mkEnv` below) plus the base
      # install/preview apps.
      base = agent-skills-nix.lib.mkAllSkillsFlake {
        inherit nixpkgs;
        source = import ./source.nix;
        skillsDir = ./skills;
        packagePrefix = "agent-skill-";
        # Thin shims in these skills delegate to the compiled Rust binaries;
        # the Nix-built skills put them on each script's PATH.
        scriptInputs = {
          git-workflow-tidy-branches = gitWorktreeManagerInputs;
          github-hygiene-gh-cli-gotchas = gitMarshalInputs;
          github-hygiene-pull-request-mirrors-commit = gitMarshalInputs;
          github-workflow-pull-request-status-line = gitMarshalInputs;
          github-workflow-pull-request-watcher = gitMarshalInputs;
          github-workflow-repo-activity = gitMarshalInputs;
        };
      };

      gitMarshalInputs = pkgs: [
        inputs.git-marshal.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
      gitWorktreeManagerInputs = pkgs: [
        inputs.git-worktree-manager.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];

      packs = {
        # All 13 git-* skills.
        agent-skills-nhooey-git-all = [
          "git-hygiene-avoid-sweeping-operations"
          "git-hygiene-branch-naming"
          "git-hygiene-commit-message-format"
          "git-hygiene-conventional-commits"
          "git-hygiene-gitignore"
          "git-hygiene-no-history-in-tracked-files"
          "git-hygiene-push-force-safely"
          "git-hygiene-ssh-remotes"
          "git-workflow-curate-unpushed"
          "git-workflow-inspect-before-commit"
          "git-workflow-push-mode"
          "git-workflow-tidy-branches"
          "git-workflow-tidy-worktrees"
        ];

        # All git-hygiene-* skills: rules-of-thumb (commit/branch style,
        # safe force-push, no sweeping commands, SSH-by-default).
        agent-skills-nhooey-git-hygiene = [
          "git-hygiene-avoid-sweeping-operations"
          "git-hygiene-branch-naming"
          "git-hygiene-commit-message-format"
          "git-hygiene-conventional-commits"
          "git-hygiene-gitignore"
          "git-hygiene-no-history-in-tracked-files"
          "git-hygiene-push-force-safely"
          "git-hygiene-ssh-remotes"
        ];

        # All git-workflow-* skills: interactive / multi-step procedures.
        agent-skills-nhooey-git-workflow = [
          "git-workflow-curate-unpushed"
          "git-workflow-inspect-before-commit"
          "git-workflow-push-mode"
          "git-workflow-tidy-branches"
          "git-workflow-tidy-worktrees"
        ];

        # All 15 github-* skills (includes the agent-tagged ones).
        agent-skills-nhooey-github-all = [
          "github-hygiene-gh-cli-gotchas"
          "github-hygiene-public-text-names-nothing-private"
          "github-hygiene-pull-request-mirrors-commit"
          "github-hygiene-refer-to-issues-and-pull-requests"
          "github-hygiene-single-commit-pull-requests"
          "github-policy-auto-delete-merged-branches"
          "github-policy-codeowners"
          "github-policy-merge-commits-only"
          "github-policy-no-hosted-ci"
          "github-policy-protect-default-branch"
          "github-workflow-browser-draft-preview"
          "github-workflow-pull-request-changeset-prompt"
          "github-workflow-pull-request-stacked"
          "github-workflow-pull-request-status-line"
          "github-workflow-pull-request-watcher"
          "github-workflow-repo-activity"
        ];

        # All github-hygiene-* skills: PR-shape discipline, issue/PR references, nothing private in public text + `gh` CLI gotchas.
        agent-skills-nhooey-github-hygiene = [
          "github-hygiene-gh-cli-gotchas"
          "github-hygiene-public-text-names-nothing-private"
          "github-hygiene-pull-request-mirrors-commit"
          "github-hygiene-refer-to-issues-and-pull-requests"
          "github-hygiene-single-commit-pull-requests"
        ];

        # All github-policy-* skills: one-time repo configuration.
        agent-skills-nhooey-github-policy = [
          "github-policy-auto-delete-merged-branches"
          "github-policy-codeowners"
          "github-policy-merge-commits-only"
          "github-policy-no-hosted-ci"
          "github-policy-protect-default-branch"
        ];

        # All github-workflow-* skills: PR lifecycle, browser drafting, repo activity / agent
        # behavior.
        agent-skills-nhooey-github-workflow = [
          "github-workflow-browser-draft-preview"
          "github-workflow-pull-request-changeset-prompt"
          "github-workflow-pull-request-stacked"
          "github-workflow-pull-request-status-line"
          "github-workflow-pull-request-watcher"
          "github-workflow-repo-activity"
        ];
      };

      # Build an `agent-skills-nix.lib.mkSkillsEnv` for one (packName,
      # skillNames) pair. The env keeps the same `nix run`/`nix build`
      # UX as a plain `symlinkJoin`, but also carries the
      # `passthru.isFlakeSkillsEnv` + `flakeSkillsEnv` records that
      # `programs.agent-skills-nix.skills` needs to expand the env back
      # into per-skill records on home-manager activation.
      # A pack list is bare skill names; `base.bySkillName` indexes the
      # per-skill drvs by that stable identity, independent of the key namespace.
      mkEnv =
        system: packName: skillNames:
        agent-skills-nix.lib.mkSkillsEnv {
          pkgs = nixpkgs.legacyPackages.${system};
          name = packName;
          skills = builtins.map (n: base.bySkillName.${system}.${n}) skillNames;
        };

      claudePlugins = import "${inputs.agent-plugins-nixpkgs}/lib" { inherit (nixpkgs) lib; };

      # The hook scripts the `git-skills-hooks` plugin runs. Each stays in
      # its skill's scripts/, where the skill documents it and the checks
      # test it; the package copies it into the plugin's scripts/, and
      # plugin/hooks/hooks.json runs it from there.
      hookScripts = [
        ./skills/github-hygiene-pull-request-mirrors-commit/scripts/pull-request-sync-check.sh
        ./skills/github-hygiene-pull-request-mirrors-commit/scripts/pull-request-write-guard.sh
      ];

      # The PR body shim copied beside the hooks.
      mirrorsCommitScripts = ./skills/github-hygiene-pull-request-mirrors-commit/scripts;
      hookPrograms = [
        "create-or-update-pull-request.sh"
      ];
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = import inputs.systems;
      imports = [
        # Bundles numtide/devshell + the whole dev-shell skills convention (the
        # stock motd, the install-skills startup that reconciles the runtime
        # skills-devshell/ sub-flake, the ci/dev/maintenance command trio, and
        # the reap-skills/update-skills-devshell pair). Configured via the
        # `agent-skills-nix.devshellSkills` options block below.
        inputs.agent-skills-nix.flakeModules.devshellSkills
        inputs.treefmt-nix.flakeModule
      ];

      # git-skills keeps the stock banner ("🚀 Entering git-skills dev shell"),
      # so only `name` is set — the module generates the motd from it.
      agent-skills-nix.devshellSkills.name = "git-skills";

      # Expose the declarative reconcile one-liner (system -> shell snippet at
      # --scope=project) so consumers like agent-skills-nixpkgs' dev shell can install
      # this pack with the same idiom the aggregate flakes use, instead of
      # reaching into apps.reconcile.program and appending the scope flag.
      flake.reconcileScript = base.reconcileScript;

      perSystem =
        { pkgs, system, ... }:
        let
          # The tests' Python, with the libraries the tests import. The
          # skills' own scripts import only the standard library.
          testPython = pkgs.python3.withPackages (ps: [ ps.pytest ]);

          # The languages of the tests in tests/, each run by its own tool.
          testLanguages = [
            "python"
            "bats"
          ];

          # `git-skills test [--language LANGUAGE] [SKILL...]`, the shell
          # script scripts/git-skills.sh, runs the tests in tests/, or in
          # each named skill's folder there, with each language's own
          # tool: pytest for Python and bats for `.bats` files. Other
          # commands go to scripts/git_skills.py, which parses SKILL.md
          # frontmatter with yq-go. The dev shell's menu lists it, and
          # `nix flake check` runs it once per language.
          git-skills = pkgs.writeShellApplication {
            name = "git-skills";
            runtimeInputs =
              gitMarshalInputs pkgs
              ++ gitWorktreeManagerInputs pkgs
              ++ [
                testPython
                pkgs.bats
                pkgs.git
                pkgs.jq
                pkgs.yq-go
              ];
            # The script's two values from Nix: the lint program, and the
            # test languages the checks below are generated from.
            runtimeEnv = {
              GIT_SKILLS_PROGRAM = "${./scripts/git_skills.py}";
              GIT_SKILLS_TEST_LANGUAGES = builtins.toString testLanguages;
            };
            text = builtins.readFile ./scripts/git-skills.sh;
          };

          # The files the `git-skills-hooks` plugin's scripts/ holds, each
          # under its own name: the hook scripts and the PR body program.
          hookFiles = pkgs.linkFarm "git-skills-hook-files" (
            builtins.map (name: {
              inherit name;
              path = "${mirrorsCommitScripts}/${name}";
            }) hookPrograms
            ++ builtins.map (script: {
              name = builtins.baseNameOf script;
              path = script;
            }) hookScripts
          );

          # `git-skills-hooks`: a hooks-only Claude Code plugin, installed
          # through agent-plugins-nixpkgs: the PostToolUse sync check and
          # the PreToolUse write guard. scripts/copy-hook-scripts.sh copies
          # them in and puts `git-marshal` on each one's PATH.
          hooks-plugin = claudePlugins.mkClaudePlugin pkgs {
            src = ./plugin;
            postPatch = "bash ${./scripts/copy-hook-scripts.sh} ${hookFiles} ${pkgs.lib.makeBinPath (gitMarshalInputs pkgs)}";
          };

          # A directory for a global `core.hooksPath`: the `pre-push` hook
          # that refuses rewriting a remote's default branch, and for every
          # other hook this git documents one that runs the repository's own.
          git-push-force-safely-hooks = pkgs.runCommand "git-push-force-safely-hooks" { } ''
            bash ${./scripts/write-forwarding-hooks.sh} \
              ${./skills/git-hygiene-push-force-safely/scripts} "$out" \
              ${pkgs.git}/share/man/man5/githooks.5.gz
          '';
        in
        {
          # `base.packages` (mkAllSkillsFlake without a `name =`) carries a
          # `default` alias and the owner-wide `agent-skills-nhooey-all`
          # aggregate. That owner-`all` is unresolvable — no single repo holds
          # all of nhooey's skills — and collides across every nhooey repo under
          # agent-skills-nixpkgs / nur-packages' last-write-wins `//` merge, so strip both
          # and expose only the `agent-skill-nhooey-*` per-skill keys plus the
          # owner+topic packs below.
          packages =
            (builtins.removeAttrs base.packages.${system} [
              "default"
              "agent-skills-nhooey-all"
            ])
            // builtins.mapAttrs (packName: skillNames: mkEnv system packName skillNames) packs
            // {
              inherit git-skills hooks-plugin git-push-force-safely-hooks;
            };

          apps = base.apps.${system};

          # The test tools and compiled Rust binaries, for running one suite by hand.
          devshells.default.packages =
            gitMarshalInputs pkgs
            ++ gitWorktreeManagerInputs pkgs
            ++ [
              testPython
              pkgs.bats
              pkgs.yq-go
            ];

          devshells.default.commands = [
            {
              category = "ci";
              name = "git-skills";
              help = "Test and lint the skills: git-skills test|lint [SKILL...]";
              package = git-skills;
            }
          ];

          # `tests-python` and `tests-bats` each run one language's tests in
          # tests/ with its own tool, through the same `git-skills test --language`
          # the dev shell runs; `skill-lint` checks the skills' frontmatter.
          # `hooks-plugin` checks the built plugin's manifest and hooks.json,
          # and that each Bash hook stays silent for a command it ignores;
          # `hooks-plugin-marshal` checks that its write guard finds `git-marshal`
          # with no PATH at all.
          checks =
            builtins.mapAttrs
              (
                name: command:
                pkgs.runCommand "git-skills-${name}"
                  {
                    nativeBuildInputs =
                      gitMarshalInputs pkgs
                      ++ gitWorktreeManagerInputs pkgs
                      ++ [
                        git-skills
                        pkgs.git
                        pkgs.jq
                      ];
                  }
                  ''
                    export HOME="$TMPDIR"
                    ${command}
                    touch "$out"
                  ''
              )
              (
                builtins.listToAttrs (
                  builtins.map (language: {
                    name = "tests-${language}";
                    value = "PRJ_ROOT=${./.} git-skills test --language ${language}";
                  }) testLanguages
                )
                // {
                  skill-lint = "git-skills --root ${./.} lint";
                  hooks-plugin = "bash ${./scripts/check-hooks-plugin.sh} ${hooks-plugin} git-skills-hooks";
                  hooks-plugin-marshal = "bash ${./scripts/check-hooks-plugin-marshal.sh} ${hooks-plugin}";
                }
              );

          treefmt = {
            projectRootFile = "flake.nix";
            programs = {
              nixfmt.enable = true;
              shfmt.enable = true;
              yamlfmt.enable = true;
            };
            settings.formatter.markdown-sentence-per-line = {
              command = pkgs.lib.getExe inputs.document-skills.packages.${system}.markdown-sentence-per-line;
              includes = [ "*.md" ];
            };
          };
        };
    };
}
