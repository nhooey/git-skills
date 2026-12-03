{
  description = "git-hygiene-push-force-safely: Claude Code skill — always force-push with --force-with-lease, never plain --force";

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
      skillName = "git-hygiene-push-force-safely";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
