{
  description = "github-workflow-repo-activity: Claude Code skill — list a GitHub user's comments, reviews, merges, pushes and branches on a repo since a time, without the Events API";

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
      skillName = "github-workflow-repo-activity";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
