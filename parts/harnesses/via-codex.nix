# grok and muse have no home-manager module: they are evaluated as the codex
# target, and `files` maps its skills, AGENTS.md and the MCP set onto their layout.
{
  perSystem = {
    lib,
    llm,
    pkgs,
    ...
  }: let
    viaCodex = {
      enable = {
        programs.codex.enable = true;
        modules.programs.aiProfile.enable = true;
      };
      target = "codex";
    };
    codexSkills = harvest: lib.mapAttrs' (n: lib.nameValuePair "skills/${n}") (harvest ".config/codex/skills");
    # programs.mcp's submodule fills every unset field with null, {} or [].
    mcpServers = hm:
      lib.mapAttrs (_: lib.filterAttrs (k: v: lib.elem k ["command" "args" "env" "url" "headers"] && !lib.elem v [null {} []]))
      (hm.programs.mcp.servers or {});
  in {
    harnesses = {
      grok =
        viaCodex
        // {
          package = llm.grok;
          configDirVar = "GROK_HOME";
          files = hm: harvest:
            codexSkills harvest
            // lib.optionalAttrs (harvest ".config/codex" ? "AGENTS.md") {
              "rules/AGENTS.md" = (harvest ".config/codex")."AGENTS.md";
            }
            // {
              "config.toml" = (pkgs.formats.toml {}).generate "grok-config.toml" {
                # uv fetches build123d's wheels on a server's first start, past grok's 30 s default.
                mcp_servers = lib.mapAttrs (_: s: s // lib.optionalAttrs (s ? command) {startup_timeout_sec = 300;}) (mcpServers hm);
              };
            };
        };

      # Muse reads MCP servers only from its own settings.json, which holds its other
      # settings too, so the wrapper merges them in there; skills come from `$config_dir`.
      muse =
        viaCodex
        // {
          package = llm.muse-code;
          files = _: codexSkills;
          setup = hm: let
            servers = pkgs.writeText "muse-mcp.json" (builtins.toJSON (lib.mapAttrs (_: s:
              s
              // {
                type =
                  if s ? url
                  then "http"
                  else "stdio";
              })
            (mcpServers hm)));
          in ''
            export TBH_USER_SKILLS_HOME="$config_dir/skills"
            settings="''${XDG_CONFIG_HOME:-$HOME/.config}/muse/settings.json"
            mkdir -p "''${settings%/*}"
            [ -s "$settings" ] || echo '{"schema_version":1}' >"$settings"
            ${lib.getExe pkgs.jq} --slurpfile s ${servers} '.mcpServers = (.mcpServers // {}) + $s[0]' "$settings" >"$settings.tmp" \
              && mv "$settings.tmp" "$settings"
          '';
        };
    };
  };
}
