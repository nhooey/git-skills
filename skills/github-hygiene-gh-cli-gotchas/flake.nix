{
  description = "github-hygiene-gh-cli-gotchas: Claude Code skill — passive reference for known traps in the gh CLI and optimistic body edits via git-marshal edit-body";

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
      skillName = "github-hygiene-gh-cli-gotchas";
      packagePrefix = "agent-skill-";
      src = ./.;
      scriptInputs = pkgs: [
        git-marshal.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
