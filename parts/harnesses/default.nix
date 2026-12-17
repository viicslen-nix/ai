# `nix run .#<harness>`: each harness's home-manager modules turned into a
# wrapper that syncs their files and execs the binary (../../builders/mkHarness.nix).
{
  imports = [
    ./native.nix
    ./opencode.nix
    ./via-codex.nix
  ];

  perSystem = {
    config,
    lib,
    mkHarness,
    ...
  }: {
    options.harnesses = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      default = {};
      description = "mkHarness arguments minus `name`, keyed by the package name.";
    };

    # No `apps`: every package is a `writeShellScriptBin`, so it carries
    # `meta.mainProgram` and `nix run .#<name>` resolves straight to it.
    config.packages =
      lib.mapAttrs (name: spec: mkHarness ({inherit name;} // spec)) config.harnesses
      // {
        default = config.packages.opencode;
        # The old name for what `opencode` now is.
        opencode2 = config.packages.opencode;
      };
  };
}
