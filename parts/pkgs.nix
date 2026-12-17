# The per-system arguments every other part takes.
{inputs, ...}: {
  perSystem = {
    pkgs,
    system,
    ...
  }: {
    _module.args = {
      pkgs = import inputs.nixpkgs {
        inherit system;
        overlays = [inputs.opencode.overlays.default];
      };
      llm = inputs.llm-agents.packages.${system};
      mkHarness = import ../builders/mkHarness.nix {inherit pkgs inputs;};
    };
  };
}
