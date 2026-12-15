{
  inputs,
  self,
  gitMarshalInputs,
  gitWorktreeManagerInputs,
  testLanguages,
  ...
}:
{
  imports = [
    inputs.devshell.flakeModule
    inputs.treefmt-nix.flakeModule
  ];

  perSystem =
    { pkgs, system, ... }:
    let
      # The tests' Python, with the libraries the tests import. The
      # skills' own scripts import only the standard library.
      testPython = pkgs.python3.withPackages (ps: [
        ps.pytest
        ps.pytest-xdist
      ]);

      git-skills = self.packages.${system}.git-skills;
      hooks-plugin = self.packages.${system}.hooks-plugin;
    in
    {
      # The test tools and compiled Rust binaries, for running one suite by hand.
      devshells.default = {
        name = "git-skills";
        motd = ''
          {14}{bold}🚀 Entering git-skills dev shell{reset}
          $(type -p menu &>/dev/null && menu)
        '';
        packages =
          gitMarshalInputs pkgs
          ++ gitWorktreeManagerInputs pkgs
          ++ [
            testPython
            pkgs.bats
            pkgs.gitleaks
            pkgs.parallel
            pkgs.yq-go
          ];
        commands = [
          {
            category = "ci";
            name = "check";
            help = "Run nix flake check";
            command = "nix flake check";
          }
          {
            category = "ci";
            name = "git-skills";
            help = "Test and lint the skills: git-skills test|lint [SKILL...]";
            package = git-skills;
          }
          {
            category = "dev";
            name = "fmt";
            help = "Format all files with treefmt";
            command = "nix fmt";
          }
        ];
      };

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
                root = ../.;
                fileset = pkgs.lib.fileset.unions [
                  ../pytest.ini
                  ../rulebooks
                  ../scripts
                  ../skills
                  ../tests
                ];
              };
              GIT_SKILLS_PROGRAM = "${../scripts/git_skills.py}";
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
              PRJ_ROOT="$src" bash ${../scripts/git-skills.sh} test --language python
              touch "$out"
            '';

        tests-bats =
          pkgs.runCommand "git-skills-tests-bats"
            {
              src = pkgs.lib.fileset.toSource {
                root = ../.;
                fileset = pkgs.lib.fileset.unions [
                  ../plugin
                  ../rulebooks
                  ../scripts
                  ../skills
                  ../tests
                ];
              };
              GIT_SKILLS_PROGRAM = "${../scripts/git_skills.py}";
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
              PRJ_ROOT="$src" bash ${../scripts/git-skills.sh} test --language bats
              touch "$out"
            '';

        skill-lint =
          pkgs.runCommand "git-skills-skill-lint"
            {
              src = pkgs.lib.fileset.toSource {
                root = ../.;
                fileset = ../skills;
              };
              nativeBuildInputs = [
                pkgs.python3
                pkgs.yq-go
              ];
            }
            ''
              export HOME="$TMPDIR"
              python3 -B ${../scripts/git_skills.py} --root "$src" lint
              touch "$out"
            '';

        hooks-plugin =
          pkgs.runCommand "git-skills-hooks-plugin"
            {
              nativeBuildInputs = [ pkgs.jq ];
            }
            ''
              export HOME="$TMPDIR"
              bash ${../scripts/check-hooks-plugin.sh} ${hooks-plugin} git-skills-hooks
              touch "$out"
            '';

        hooks-plugin-marshal = pkgs.runCommand "git-skills-hooks-plugin-marshal" { } ''
          export HOME="$TMPDIR"
          bash ${../scripts/check-hooks-plugin-marshal.sh} ${hooks-plugin}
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
}
