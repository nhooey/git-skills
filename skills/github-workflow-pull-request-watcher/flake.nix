{
  description = "github-workflow-pull-request-watcher: Claude Code skill — background Monitor that polls PR check-runs/comments/state and reacts to each event, cleaning up on merge as the project's saved answer says";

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
      skillName = "github-workflow-pull-request-watcher";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
