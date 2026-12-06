{
  description = "github-pull-requests: Agent skill — commit-mirrored single-commit PRs, stacks, status lines, watchers, repo activity, browser drafting, and gh CLI gotchas via git-marshal";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    agent-skills-nix = {
      url = "github:nhooey/agent-skills-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-marshal = {
      url = "github:nhooey/git-marshal";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      agent-skills-nix,
      git-marshal,
      ...
    }:
    agent-skills-nix.lib.mkSkillFlake {
      inherit nixpkgs;
      source = import ../../source.nix;
      skillName = "github-pull-requests";
      packagePrefix = "agent-skill-";
      src = ./.;
      extraDirs = [
        "harness"
        "model-tiers"
      ];
      scriptInputs = pkgs: [
        git-marshal.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
