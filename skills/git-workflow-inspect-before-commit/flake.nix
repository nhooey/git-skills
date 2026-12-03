{
  description = "git-workflow-inspect-before-commit: Claude Code skill — inspect/stage/review (git status/diff/diff --cached) before every commit";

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
      skillName = "git-workflow-inspect-before-commit";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
