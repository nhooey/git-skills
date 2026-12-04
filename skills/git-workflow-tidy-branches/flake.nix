{
  description = "git-workflow-tidy-branches: Claude Code skill — report and apply branch cleanups via git-worktree-manager branches";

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
      skillName = "git-workflow-tidy-branches";
      packagePrefix = "agent-skill-";
      src = ./.;
      scriptInputs = pkgs: [
        git-worktree-manager.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
