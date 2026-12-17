# Designing and slicing 3D prints: the print3d integration, and OrcaSlicer open beside it.
{
  perSystem = {
    lib,
    pkgs,
    ...
  }: {
    profiles.print3d = {
      module.modules.programs.ai.integrations.print3d = {
        enable = true;
        organic.enable = true;
      };

      # Once per launch; the harnesses T3 Code spawns inherit the flag and skip it.
      preLaunch = lib.optionalString (lib.meta.availableOn pkgs.stdenv.hostPlatform pkgs.orca-slicer) ''
        if [ -z "''${AI_SLICER_STARTED:-}" ] && [ -n "''${WAYLAND_DISPLAY:-}''${DISPLAY:-}" ] \
          && ! ${pkgs.procps}/bin/pgrep -f orca-slicer >/dev/null; then
          ${pkgs.util-linux}/bin/setsid -f "$(command -v orca-slicer || echo ${lib.getExe pkgs.orca-slicer})" >/dev/null 2>&1
        fi
        export AI_SLICER_STARTED=1
      '';
    };
  };
}
