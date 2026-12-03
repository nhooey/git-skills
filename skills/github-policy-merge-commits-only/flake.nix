{
  description = "github-policy-merge-commits-only: Claude Code skill — disable squash and rebase merges; every PR lands as a merge commit";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    agent-skills-nix = {
      url = "github:nhooey/agent-skills-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, agent-skills-nix, ... }:
    agent-skills-nix.lib.mkSkillFlake {
      inherit nixpkgs;
      source = import ../../source.nix;
      skillName = "github-policy-merge-commits-only";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
