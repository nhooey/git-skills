{
  description = "git-workflow-curate-unpushed: Claude Code skill — squash noise + amend forward to curate unpushed history";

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
      skillName = "git-workflow-curate-unpushed";
      packagePrefix = "agent-skill-";
      src = ./.;
    };
}
