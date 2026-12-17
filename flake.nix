{
  description = "AI harness configuration — shared config and per-harness modules";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    packages = {
      url = "github:viicslen-nix/packages";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.llm-agents.follows = "llm-agents";
    };

    # The harness packages (claude-code, codex, copilot-cli, opencode2, …).
    # Leave `nixpkgs` un-overridden — it is what keeps cache.numtide.com hitting.
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
    };

    # opencode v1, which ships its own package and overlay.
    # Don't add a nixpkgs follows: upstream's node_modules hash only matches its own pinned bun.
    opencode = {
      url = "github:anomalyco/opencode";
    };

    # pi's package and home-manager module. Don't add a nixpkgs follows:
    # pi.cachix.org only hits against upstream's own pin.
    pi = {
      url = "github:lukasl-dev/pi.nix";
      inputs.flake-parts.follows = "flake-parts";
    };

    # Skill helpers: mkSkillAttrSet, selectFromInput, patchSkill.
    viicslen-lib = {
      url = "github:viicslen-nix/lib";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    mattpocock-skills = {
      url = "github:mattpocock/skills";
      flake = false;
    };

    typesafe-skills = {
      url = "github:typesafe-ai/skills";
      flake = false;
    };

    tstack-skills = {
      url = "github:t3dotgg/tstack";
      flake = false;
    };

    ponytail = {
      url = "github:DietrichGebert/ponytail";
      flake = false;
    };

    flake-parts.url = "github:hercules-ci/flake-parts";

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # home-manager is reached through omniflake's index rather than carrying an
    # input of its own; see the `inputs` binding in `outputs` below. Consumers
    # should point this at their own omniflake so only one copy is locked.
    omniflake = {
      url = "github:fzakaria/omniflake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = rawInputs @ {flake-parts, ...}: let
    # home-manager under its old name, so `inputs.home-manager` still resolves
    # for mkHarness and in `aiInputs`.
    inputs = rawInputs // {home-manager = rawInputs.omniflake.flakes.home-manager;};
  in
    flake-parts.lib.mkFlake {inherit inputs;} {
      imports = [
        ./parts/pkgs.nix
        ./parts/dev.nix
        ./parts/modules.nix
        ./parts/harnesses
        ./parts/profiles
      ];

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
        "x86_64-darwin"
      ];
    };
}
