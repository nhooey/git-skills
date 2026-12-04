{
  description = "github-hygiene-pull-request-mirrors-commit: Claude Code skill — one commit per PR; title = subject, body = body, rendered and synced via git-marshal";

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
      skillName = "github-hygiene-pull-request-mirrors-commit";
      packagePrefix = "agent-skill-";
      src = ./.;
      scriptInputs = pkgs: [
        git-marshal.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
