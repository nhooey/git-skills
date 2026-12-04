{
  description = "github-workflow-pull-request-status-line: Claude Code skill — surface PRs as live status lines and aligned tables via git-marshal status";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    agent-skills-nix = {
      url = "github:nhooey/agent-skills-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    git-marshal = {
      url = "github:nhooey/git-marshal";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      agent-skills-nix,
      git-marshal,
      ...
    }:
    agent-skills-nix.lib.mkSkillFlake {
      inherit nixpkgs;
      source = import ../../source.nix;
      skillName = "github-workflow-pull-request-status-line";
      packagePrefix = "agent-skill-";
      src = ./.;
      scriptInputs = pkgs: [
        git-marshal.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
