# Formatting, checks and the shell the `just` recipes run in.
{inputs, ...}: {
  imports = [inputs.treefmt-nix.flakeModule];

  perSystem = {pkgs, ...}: {
    treefmt.imports = [../treefmt.nix];

    # `statix fix`, which treefmt runs, silently skips what it cannot fix (W20).
    checks.statix = pkgs.runCommandLocal "statix-check" {} ''
      ${pkgs.lib.getExe pkgs.statix} check ${../.} && touch $out
    '';

    # Everything `just` reaches for. `gh skill` is a preview command, so a
    # gh old enough to lack it makes every recipe here fail.
    devShells.default = pkgs.mkShell {
      packages = with pkgs; [
        gh
        git
        just
        alejandra
        util-linux # column, for `just skills`
      ];

      shellHook = ''
        echo "ai — just vendor-skills <owner/repo> [skill|--all] | update-skills | skill-changes | skills"
      '';
    };
  };
}
