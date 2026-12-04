{
  description = "github-workflow-repo-activity: Claude Code skill — list a GitHub user's repository activity timeline via git-marshal activity";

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
      skillName = "github-workflow-repo-activity";
      packagePrefix = "agent-skill-";
      src = ./.;
      scriptInputs = pkgs: [
        git-marshal.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
