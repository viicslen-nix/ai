{inputs, ...}: {
  perSystem = {
    llm,
    system,
    ...
  }: let
    v1 = inputs.opencode.packages.${system}.default;
  in {
    harnesses = {
      opencode = {
        modules = [../../hmModules/opencode/v2.nix];
        enable = {
          modules.programs.opencode.enable = true;
          modules.programs.aiProfile.enable = true;
        };
        package = llm.opencode2;
        mainProgram = "opencode2";
        target = "opencode";
        configDirVar = "OPENCODE_CONFIG_DIR";
        relDir = ".config/opencode2";
      };

      # v1, kept reachable while it is retired. `op1` is the short alias.
      opencode1 = {
        modules = [../../hmModules/opencode/v1.nix];
        enable = {
          modules.programs.opencode1.enable = true;
          modules.programs.aiProfile.enable = true;
        };
        package = v1;
        mainProgram = "opencode";
        aliases = ["op1"];
        target = "opencode1";
        configDirVar = "OPENCODE_CONFIG_DIR";
      };

      oh-my-opencode = {
        modules = [
          ../../hmModules/opencode/v1.nix
          ../../hmModules/opencode/oh-my.nix
        ];
        enable = {
          modules.programs.opencode1.enable = true;
          modules.programs.aiProfile.enable = true;
        };
        package = v1;
        mainProgram = "opencode";
        target = "opencode1";
        configDirVar = "OPENCODE_CONFIG_DIR";
        # The v1 module writes `opencode1/`; this variant keeps its own directory.
        relDir = ".config/opencode1";
        destDir = ".config/oh-my-opencode";
      };
    };
  };
}
