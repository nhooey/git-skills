{
  description = "git-hygiene-ssh-remotes: Claude Code skill — prefer SSH (git@github.com:owner/repo.git) over HTTPS for git remotes";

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
      skillName = "git-hygiene-ssh-remotes";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
