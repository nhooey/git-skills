{
  description = "git-hygiene-and-workflows: Agent skill — local git hygiene, safe force-push, commit format, push mode, and branch/worktree tidying";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    agent-skills-nix = {
      url = "github:nhooey/agent-skills-nix";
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
      agent-skills-nix,
      git-worktree-manager,
      ...
    }:
    agent-skills-nix.lib.mkSkillFlake {
      inherit nixpkgs;
      source = import ../../source.nix;
      skillName = "git-hygiene-and-workflows";
      packagePrefix = "agent-skill-";
      src = ./.;
      extraDirs = [
        "harness"
        "model-tiers"
      ];
      scriptInputs = pkgs: [
        git-worktree-manager.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
