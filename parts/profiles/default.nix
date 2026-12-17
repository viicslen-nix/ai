# `.#profile.<p>` is T3 Code driving the harnesses below, `.#profile.<p>.<harness>`
# one alone; each syncs to `<dir>-<p>` so it never trades files with the plain harness.
{
  imports = [./print3d.nix];

  perSystem = {
    config,
    lib,
    llm,
    mkHarness,
    pkgs,
    ...
  }: let
    mkProfile = profile: {
      module,
      preLaunch ? "",
    }: let
      wrappers =
        lib.mapAttrs (name: spec: let
          relDir = spec.relDir or ".config/${name}";
        in
          mkHarness (spec
            // {
              inherit name relDir preLaunch;
              modules = (spec.modules or []) ++ [module];
              destDir = "${spec.destDir or relDir}-${profile}";
              aliases = [];
            }))
        # antigravity has no config-dir knob, so a profile cannot keep it apart.
        (lib.getAttrs ["claude" "codex" "opencode" "pi" "copilot" "grok" "muse"] config.harnesses);

      # t3code's wrapper puts its provider CLIs first on PATH, ahead of the caller's.
      t3 = llm.t3code.override {providerPackages = lib.attrValues wrappers;};
      t3code = pkgs.writeShellScriptBin "t3code-${profile}" ''
        ${preLaunch}
        export T3CODE_HOME="''${XDG_DATA_HOME:-$HOME/.local/share}/t3code-${profile}"
        exec ${t3.desktop}/bin/t3code-desktop "$@"
      '';
    in
      t3code // wrappers // {inherit t3code;};
  in {
    options.profiles = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      default = {};
      description = "Per profile: `module`, added to every harness, and `preLaunch`, shell run before each starts.";
    };

    # Not `packages`: a profile is an attrset of harnesses, which `nix flake check` rejects there.
    config.legacyPackages.profile = lib.mapAttrs mkProfile config.profiles;
  };
}
