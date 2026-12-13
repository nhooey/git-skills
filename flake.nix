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
    agent-plugins-nix = {
      url = "github:nhooey/agent-plugins-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        systems.follows = "systems";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        agent-skills-nix.follows = "agent-skills-nix";
      };
    };
    # `agent-skills-nix` is the builder library, not a skill — it turns skill
    # directories into installable flakes and aggregates them, and also exports
    # `flakeModules.devshellSkills` (which bundles numtide/devshell), so this
    # flake needs no `devshell` input of its own.
    agent-skills-nix = {
      url = "github:nhooey/agent-skills-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        systems.follows = "systems";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
      };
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
    # Crane/Rust flakes keep their own nixpkgs and crane pins (no nixpkgs.follows
    # or crane.follows) so craneLib.buildDepsOnly derivations stay cache-aligned
    # with upstream builds across independent nixpkgs bumps.
    git-marshal = {
      url = "github:nhooey/git-marshal";
      inputs = {
        systems.follows = "systems";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        agent-skills-nix.follows = "agent-skills-nix";
      };
    };
    git-worktree-manager = {
      url = "github:nhooey/git-worktree-manager";
      inputs = {
        systems.follows = "systems";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        agent-skills-nix.follows = "agent-skills-nix";
      };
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
        extraDirs = [
          "harness"
          "model-tiers"
        ];
        # Thin shims in these skills delegate to the compiled Rust binaries;
        # the Nix-built skills put them on each script's PATH.
        scriptInputs = {
          git-hygiene-and-workflows = pkgs: gitWorktreeManagerInputs pkgs ++ gitMarshalInputs pkgs;
          github-pull-requests = gitMarshalInputs;
        };
      };

      gitMarshalInputs = pkgs: [
        inputs.git-marshal.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
      gitWorktreeManagerInputs = pkgs: [
        inputs.git-worktree-manager.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];

      packs = {
        # Local git hygiene and workflow umbrella skill.
        agent-skills-nhooey-git-all = [
          "git-hygiene-and-workflows"
        ];

        agent-skills-nhooey-git-hygiene = [
          "git-hygiene-and-workflows"
        ];

        agent-skills-nhooey-git-workflow = [
          "git-hygiene-and-workflows"
        ];

        # All GitHub umbrella skills (pull requests + repo policies).
        agent-skills-nhooey-github-all = [
          "github-pull-requests"
          "github-repo-policies"
        ];

        agent-skills-nhooey-github-hygiene = [
          "github-pull-requests"
        ];

        agent-skills-nhooey-github-policy = [
          "github-repo-policies"
        ];

        agent-skills-nhooey-github-workflow = [
          "github-pull-requests"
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

      # The hook scripts the `git-skills-hooks` plugin runs. Each stays in
      # its skill's scripts/, where the skill documents it and the checks
      # test it; the package copies it into the plugin's scripts/, and
      # plugin/hooks/hooks.json runs it from there.
      hookScripts = [
        ./skills/git-hygiene-and-workflows/scripts/inspect-staged-diff.sh
        ./skills/git-hygiene-and-workflows/scripts/inspect_staged_diff.py
        ./skills/git-hygiene-and-workflows/scripts/record-model-usage.sh
        ./skills/git-hygiene-and-workflows/scripts/record_model_usage.py
        ./skills/github-pull-requests/scripts/pull-request-sync-check.sh
        ./skills/github-pull-requests/scripts/git-guard.sh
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
          testPython = pkgs.python3.withPackages (ps: [
            ps.pytest
            ps.pytest-xdist
          ]);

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
                pkgs.gitleaks
                pkgs.jq
                pkgs.parallel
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

          # The hook scripts the `git-skills-hooks` plugin's scripts/ holds.
          hookFiles = pkgs.linkFarm "git-skills-hook-files" (
            builtins.map (script: {
              name = builtins.baseNameOf script;
              path = script;
            }) hookScripts
          );

          # `git-skills-hooks`: a hooks-only Claude Code plugin, installed
          # through agent-plugins-nixpkgs: the PostToolUse sync check, the
          # PreToolUse write guard and staged debug-logging check, and the
          # Stop/SubagentStop model usage counter. scripts/copy-hook-scripts.sh
          # copies them in and puts `git-marshal`, `python3`, and `git` on each
          # Bash script's PATH.
          hooks-plugin = inputs.agent-plugins-nix.lib.mkClaudePlugin pkgs {
            src = ./plugin;
            postPatch = "bash ${./scripts/copy-hook-scripts.sh} ${hookFiles} ${
              pkgs.lib.makeBinPath (
                gitMarshalInputs pkgs
                ++ [
                  pkgs.python3
                  pkgs.git
                ]
              )
            }";
          };

          # A directory for a global `core.hooksPath`: `pre-commit` (`gitleaks`),
          # `commit-msg` (`git-marshal commit-msg`), `pre-push` (default-branch
          # guard + `git-marshal pre-push`), and for every other hook this git
          # documents one that runs the repository's own.
          git-push-force-safely-hooks = pkgs.runCommand "git-push-force-safely-hooks" { } ''
            bash ${./scripts/write-forwarding-hooks.sh} \
              ${./skills/git-hygiene-and-workflows/scripts} "$out" \
              ${pkgs.git}/share/man/man5/githooks.5.gz \
              ${pkgs.lib.makeBinPath (gitMarshalInputs pkgs ++ [ pkgs.gitleaks ])}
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
              pkgs.gitleaks
              pkgs.parallel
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
          # tests/ with its own tool, through the same `scripts/git-skills.sh`
          # the dev shell runs; `skill-lint` checks the skills' frontmatter.
          # `hooks-plugin` checks the built plugin's manifest and hooks.json,
          # and that each Bash hook stays silent for a command it ignores;
          # `hooks-plugin-marshal` checks that its write guard finds `git-marshal`
          # with no PATH at all. Each check scopes its source with
          # `lib.fileset.toSource` and declares only the `nativeBuildInputs` it
          # uses so doc-only edits hit the store cache and `skill-lint` /
          # `tests-python` pull zero Rust binaries.
          checks = {
            tests-python =
              pkgs.runCommand "git-skills-tests-python"
                {
                  src = pkgs.lib.fileset.toSource {
                    root = ./.;
                    fileset = pkgs.lib.fileset.unions [
                      ./.cc-safety-net
                      ./pytest.ini
                      ./scripts
                      ./skills
                      ./tests
                    ];
                  };
                  GIT_SKILLS_PROGRAM = "${./scripts/git_skills.py}";
                  GIT_SKILLS_TEST_LANGUAGES = builtins.toString testLanguages;
                  nativeBuildInputs = [
                    testPython
                    pkgs.git
                    pkgs.gitleaks
                    pkgs.yq-go
                  ];
                }
                ''
                  export HOME="$TMPDIR"
                  PRJ_ROOT="$src" bash ${./scripts/git-skills.sh} test --language python
                  touch "$out"
                '';

            tests-bats =
              pkgs.runCommand "git-skills-tests-bats"
                {
                  src = pkgs.lib.fileset.toSource {
                    root = ./.;
                    fileset = pkgs.lib.fileset.unions [
                      ./.cc-safety-net
                      ./plugin
                      ./scripts
                      ./skills
                      ./tests
                    ];
                  };
                  GIT_SKILLS_PROGRAM = "${./scripts/git_skills.py}";
                  GIT_SKILLS_TEST_LANGUAGES = builtins.toString testLanguages;
                  nativeBuildInputs =
                    gitMarshalInputs pkgs
                    ++ gitWorktreeManagerInputs pkgs
                    ++ [
                      pkgs.bats
                      pkgs.git
                      pkgs.jq
                      pkgs.parallel
                      pkgs.python3
                      pkgs.yq-go
                    ];
                }
                ''
                  export HOME="$TMPDIR"
                  PRJ_ROOT="$src" bash ${./scripts/git-skills.sh} test --language bats
                  touch "$out"
                '';

            skill-lint =
              pkgs.runCommand "git-skills-skill-lint"
                {
                  src = pkgs.lib.fileset.toSource {
                    root = ./.;
                    fileset = ./skills;
                  };
                  nativeBuildInputs = [
                    pkgs.python3
                    pkgs.yq-go
                  ];
                }
                ''
                  export HOME="$TMPDIR"
                  python3 -B ${./scripts/git_skills.py} --root "$src" lint
                  touch "$out"
                '';

            hooks-plugin =
              pkgs.runCommand "git-skills-hooks-plugin"
                {
                  nativeBuildInputs = [ pkgs.jq ];
                }
                ''
                  export HOME="$TMPDIR"
                  bash ${./scripts/check-hooks-plugin.sh} ${hooks-plugin} git-skills-hooks
                  touch "$out"
                '';

            hooks-plugin-marshal = pkgs.runCommand "git-skills-hooks-plugin-marshal" { } ''
              export HOME="$TMPDIR"
              bash ${./scripts/check-hooks-plugin-marshal.sh} ${hooks-plugin}
              touch "$out"
            '';
          };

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
