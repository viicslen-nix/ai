{
  lib,
  cfg,
  pkgs,
  config,
  mcps,
}:
with lib; let
  gcfg = cfg.integrations.gateway;
  yaml = pkgs.formats.yaml {};

  # Keep the computed attrs first in the merge, or a per-server value can't win.
  toBackend = server:
    (
      if (server.url or null) != null
      then
        {
          http_url = server.url;
          streamable_http = !hasSuffix "/sse" server.url;
        }
        // optionalAttrs (server ? env) {inherit (server) env;}
      else {
        command = escapeShellArgs ([server.command] ++ (server.args or []));
        # The service's HOME is its state dir; hand stdio backends the real one back. The gateway passes them
        # only HOME, PATH and TMPDIR, so forward the runtime dir too (it expands `${…}` from its own env).
        env =
          {
            HOME = config.home.homeDirectory;
            XDG_RUNTIME_DIR = "\${XDG_RUNTIME_DIR}";
          }
          // (server.env or {});
      }
    )
    // removeAttrs server ["command" "args" "url" "env"];

  # Leave `meta_mcp.warm_start` unset; naming backends there narrows warm-start to them.
  settings =
    recursiveUpdate {
      server =
        {inherit (gcfg) port;}
        // optionalAttrs (gcfg.requestTimeout != null) {request_timeout = "${toString gcfg.requestTimeout}s";};
      backends = mapAttrs (_: toBackend) mcps;
      # It caches every tool result by its arguments, so re-checking a changed file returns the old verdict.
      cache.enabled = false;
    }
    gcfg.settings;

  configFile = yaml.generate "gateway.yaml" settings;
in {
  # The single MCP entry every AI CLI gets when the gateway is on; everything
  # else is reached through its meta tools.
  servers.gateway.url = "http://127.0.0.1:${toString gcfg.port}/mcp";

  options = {
    gateway = {
      enable = mkEnableOption (mdDoc "routing every `modules.programs.ai.mcps` server through mcp-gateway");

      package = mkOption {
        type = types.package;
        default = pkgs.mcp-gateway;
        defaultText = literalExpression "pkgs.mcp-gateway";
        description = mdDoc "The mcp-gateway package to run.";
      };

      port = mkOption {
        type = types.port;
        default = 39400;
        description = mdDoc "Port the gateway listens on (loopback only).";
      };

      requestTimeout = mkOption {
        type = types.nullOr types.ints.positive;
        default = null;
        example = 320;
        description = mdDoc ''
          Seconds a backend call may take, as `server.request_timeout`. Also gives
          Claude Code's gateway entry a `timeout` 10 s longer, past its 60 s
          per-request default. Null keeps both defaults (gateway: 30 s).
        '';
      };

      settings = mkOption {
        inherit (yaml) type;
        default = {};
        description = mdDoc "Extra `gateway.yaml` settings, merged over the generated `server`/`backends` sections.";
        example = literalExpression ''
          {
            capabilities = {
              enabled = true;
              directories = ["./capabilities"];
            };
          }
        '';
      };
    };
  };

  assertions = [
    {
      assertion =
        !gcfg.enable
        || all (server: all isString (attrValues (server.env or {}))) (attrValues mcps);
      message = "`modules.programs.ai.integrations.gateway.enable` cannot route an MCP server that uses `env.<name>.file`; mcp-gateway only accepts literal environment values.";
    }
  ];

  config = mkIf gcfg.enable {
    home.packages = optional gcfg.installPackage gcfg.package;

    xdg.configFile."mcp-gateway/gateway.yaml".source = configFile;

    # Only `serve` falls back to ~/.config; without this the other subcommands read cwd.
    home.sessionVariables.MCP_GATEWAY_CONFIG = "${config.xdg.configHome}/mcp-gateway/gateway.yaml";

    systemd.user.services.mcp-gateway = {
      Unit = {
        Description = "MCP Gateway";
        After = ["network.target"];
      };

      Service = {
        ExecStart = "${getExe gcfg.package} --config ${configFile} serve";
        Restart = "on-failure";
        RestartSec = "5s";
        Environment = [
          # stdio backends shell out to npx and friends.
          "PATH=${config.home.profileDirectory}/bin:/run/current-system/sw/bin:/run/wrappers/bin"
          # Its state paths are hardcoded under $HOME/.mcp-gateway; this is the only lever.
          "HOME=%S/mcp-gateway"
        ];
        StateDirectory = "mcp-gateway";
      };

      Install.WantedBy = ["default.target"];
    };
  };
}
