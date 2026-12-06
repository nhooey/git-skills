{
  description = "github-repo-policies: Agent skill — GitHub repo setup policies (Rulesets API default-branch protection, auto-delete merged branches, CODEOWNERS, merge commits only, no hosted CI)";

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
      skillName = "github-repo-policies";
      packagePrefix = "agent-skill-";
      src = ./.;
      extraDirs = [
        "harness"
        "model-tiers"
      ];
    };
}
