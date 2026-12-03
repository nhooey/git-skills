{
  description = "github-hygiene-refer-to-issues-and-pull-requests: Claude Code skill — refer to GitHub issues, PRs and commits by number plus title, linked; branch names only in parentheses after their PR";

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
      skillName = "github-hygiene-refer-to-issues-and-pull-requests";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
