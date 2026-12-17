# The home-manager and NixOS modules this flake exports.
{inputs, ...}: let
  # `aiInputs`, not `inputs`: home-manager's `extraSpecialArgs` wins over
  # `_module.args`, so a consumer passing its own `inputs` would silently
  # shadow ours. It lives in a keyed module of its own because the option is
  # unique — defining it in each wrapper is four conflicting definitions.
  argsModule = {
    key = "viicslen-ai:args";
    _module.args.aiInputs = inputs;
  };

  # The `key` is not decoration either: two presets import the same module,
  # and the module system dedupes only by key.
  mkHmModule = name: path: {
    key = "viicslen-ai:${name}";
    imports = [argsModule path];
  };

  # Paired here, not imported from ../hmModules/pi: an `imports` reading
  # `aiInputs` recurses, since that arg comes from `_module.args`.
  piModule.imports = [inputs.pi.homeModules.default ../hmModules/pi];
in {
  flake = {
    homeManagerModules = {
      # Everything, for a consumer that wants the lot — including the
      # opinions, which is the point of asking for all of it. `mkDefault`, so
      # `enable = false` still turns them off.
      default.imports = [
        ({lib, ...}: {
          key = "viicslen-ai:profile-on";
          config.modules.programs.aiProfile.enable = lib.mkDefault true;
        })
        (mkHmModule "ai" ../hmModules/ai)
        (mkHmModule "profile" ../hmModules/profile.nix)
        (mkHmModule "claude-code" ../hmModules/claude-code)
        (mkHmModule "opencode" ../hmModules/opencode/v2.nix)
        (mkHmModule "opencode1" ../hmModules/opencode/v1.nix)
        (mkHmModule "pi" piModule)
        (mkHmModule "t3code" ../hmModules/t3code)
      ];

      ai = mkHmModule "ai" ../hmModules/ai;
      claude-code = mkHmModule "claude-code" ../hmModules/claude-code;
      opencode = mkHmModule "opencode" ../hmModules/opencode/v2.nix;
      opencode1 = mkHmModule "opencode1" ../hmModules/opencode/v1.nix;
      # The old name for what `opencode` now is.
      opencode2 = mkHmModule "opencode" ../hmModules/opencode/v2.nix;
      opencode-service = mkHmModule "opencode-service" ../hmModules/opencode/service.nix;
      pi = mkHmModule "pi" piModule;
      profile = mkHmModule "profile" ../hmModules/profile.nix;
      t3code = mkHmModule "t3code" ../hmModules/t3code;
    };

    nixosModules = {
      opencode-web = {
        key = "viicslen-ai:opencode-web";
        imports = [../nixosModules/opencode-web.nix];
        # Same shadowing hazard as the home-manager side: the consumer's
        # `specialArgs.inputs` is not ours.
        _module.args.aiInputs = inputs;
        nixpkgs.overlays = [inputs.opencode.overlays.default];
      };
    };
  };
}
