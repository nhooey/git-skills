{
  description = "github-hygiene-gh-cli-gotchas: Claude Code skill — passive reference for known traps in the gh CLI (pr edit exits 1, --json merged invalid, self-approval blocked, rename closes PRs)";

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
      skillName = "github-hygiene-gh-cli-gotchas";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
