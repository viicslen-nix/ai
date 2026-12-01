{
  lib,
  cfg,
  pkgs,
  aiInputs,
  osConfig,
  isAttrs,
}:
with lib; let
  bh = cfg.integrations.browser-harness;
  inherit (bh) package headless;
  cdpUrl = "http://127.0.0.1:${toString headless.port}";
  backendPort = headless.port + 1;
  backendUrl = "http://127.0.0.1:${toString backendPort}";

  # Appended at build time: patchSkill would readFile the built package, which is IFD.
  localNotes = pkgs.writeText "browser-harness-local.md" (''

      ## On this machine

    ''
    + optionalString headless.enable ''
      - A shared headless Chromium answers at `${cdpUrl}` (its own profile).
        The first connection starts it, and it stops once every client has
        disconnected. Use it: the MCP server is attached to it, and from the CLI set
        `BU_CDP_URL=${cdpUrl}`. Do not launch a Chromium of your own.
      - For parallel or isolated work, give each task its own `BU_NAME`
        against that same browser; every named daemon gets its own tab.
    ''
    + ''
      - A named daemon never exits on its own, not when its browser closes and
        not when your session ends, and while it lives it keeps the headless
        browser running. When the task is done, stop every
        `BU_NAME` you started: `BU_NAME=<name> browser-harness --reload`.
        Never stop `default` or `headless` (the MCP server's daemon).
    '');
  skill = pkgs.runCommand "browser-harness-SKILL.md" {} ''
    cat ${package}/${package.pythonModule.sitePackages}/browser_harness/SKILL.md ${localNotes} > $out
  '';

  # Chromium locks a profile to one instance, so the headed window takes over
  # the service's profile and port, and hands both back when it closes.
  profileLauncher = pkgs.writeShellScriptBin "browser-harness-profile" ''
    set -u
    # Keep in sync with the service's --user-data-dir (%D is XDG_DATA_HOME).
    profile="''${XDG_DATA_HOME:-$HOME/.local/share}/browser-harness/chrome"
    browser=(${getExe headless.browser} --user-data-dir="$profile" --no-first-run --no-default-browser-check)

    exec 9>"''${XDG_RUNTIME_DIR:-/tmp}/browser-harness-profile.lock"
    if ! ${pkgs.util-linux}/bin/flock -n 9; then
      # Already open: this only adds a window to it.
      exec "''${browser[@]}" "$@"
    fi

    systemctl --user stop browser-harness-cdp.socket browser-harness-cdp.service browser-harness-chrome.service
    trap 'systemctl --user reset-failed browser-harness-chrome.service 2>/dev/null; systemctl --user start browser-harness-cdp.socket' EXIT
    "''${browser[@]}" --remote-debugging-address=127.0.0.1 --remote-debugging-port=${toString headless.port} "$@"
  '';
in {
  mcps = {
    browser-harness =
      {
        command = getExe' package "browser-harness-mcp";
      }
      // optionalAttrs headless.enable {
        # BU_NAME keys the daemon; sharing `default` would reuse one attached to the real browser.
        env = {
          BU_CDP_URL = cdpUrl;
          BU_NAME = "headless";
          BH_IDLE_TIMEOUT = toString headless.idleTimeout;
        };
      };
  };

  skills = {
    browser-harness = "${skill}";
  };

  options = {
    browser-harness = {
      enable = mkEnableOption (mdDoc "Browser Harness CLI, MCP server and skill for shared ai tooling");

      package = mkOption {
        type = types.package;
        default = aiInputs.packages.packages.${pkgs.stdenv.hostPlatform.system}.python.browser-harness;
        defaultText = literalExpression "aiInputs.packages.packages.\${system}.python.browser-harness";
        description = mdDoc "The browser-harness package. Must be built with its MCP server.";
      };

      headless = {
        enable = mkEnableOption (mdDoc ''
          a headless Chromium on its own profile for the MCP server. Agents drive it
          instead of your browser; the `browser-harness` CLI still attaches to your real one
        '');

        browser = mkOption {
          type = types.package;
          default = pkgs.chromium;
          defaultText = literalExpression "pkgs.chromium";
          description = mdDoc "Chromium-based browser run headless.";
        };

        port = mkOption {
          type = types.port;
          default = 9333;
          description = mdDoc "Loopback port that starts the headless browser on first connection. Chromium itself listens on `port + 1`.";
        };

        idleTimeout = mkOption {
          type = types.ints.positive;
          default = 600;
          description = mdDoc "Seconds without a request before the MCP server's and jev's daemons disconnect, which lets the browser stop.";
        };

        profileLauncher.enable =
          mkEnableOption (mdDoc "`browser-harness-profile` and its desktop entry, which open the headless profile in a window to log in")
          // {
            default = attrByPath ["services" "graphical-desktop" "enable"] false osConfig;
            defaultText = literalExpression "osConfig.services.graphical-desktop.enable or false";
          };
      };
    };
  };

  config = mkIf bh.enable (mkMerge [
    (mkIf bh.installPackage {home.packages = [package];})

    (mkIf headless.enable {
      systemd.user.sockets.browser-harness-cdp = {
        Unit.Description = "Starts the headless Chromium for browser-harness agents on demand";
        Socket.ListenStream = "127.0.0.1:${toString headless.port}";
        Install.WantedBy = ["sockets.target"];
      };

      systemd.user.services = {
        browser-harness-cdp = {
          Unit = {
            Description = "Proxy to the headless Chromium for browser-harness agents";
            Requires = ["browser-harness-chrome.service"];
            After = ["browser-harness-chrome.service"];
          };
          Service.ExecStart = "${pkgs.systemd}/lib/systemd/systemd-socket-proxyd --exit-idle-time=1min 127.0.0.1:${toString backendPort}";
        };

        browser-harness-chrome = {
          Unit = {
            Description = "Headless Chromium for browser-harness agents";
            StopWhenUnneeded = true;
          };
          Service = {
            # %D is XDG_DATA_HOME. A non-default profile also skips Chrome's "Allow remote debugging?" prompt.
            ExecStart = escapeShellArgs [
              (getExe headless.browser)
              "--headless=new"
              "--remote-debugging-address=127.0.0.1"
              "--remote-debugging-port=${toString backendPort}"
              "--user-data-dir=%D/browser-harness/chrome"
              "--no-first-run"
              "--no-default-browser-check"
            ];
            # Keep: the proxy forwards the first connection the moment this unit is up.
            ExecStartPost = "${pkgs.bash}/bin/bash -c 'for _ in {1..150}; do ${getExe pkgs.curl} -sf -o /dev/null ${backendUrl}/json/version && exit 0; sleep 0.2; done; exit 1'";
            Restart = "on-failure";
          };
        };
      };
    })

    (mkIf (headless.enable && headless.profileLauncher.enable) {
      home.packages = [profileLauncher];

      xdg.desktopEntries.browser-harness-profile = {
        name = "Browser Harness Profile";
        genericName = "Agent browser profile";
        comment = "Open the headless agents' Chromium profile in a window to log in or manage sessions";
        exec = "browser-harness-profile %U";
        icon = "chromium";
        terminal = false;
        categories = ["Network"];
      };
    })
  ]);

  warnings =
    optional (bh.enable && !(isAttrs cfg.skills))
    "`modules.programs.ai.integrations.browser-harness.enable` adds the browser-harness skill only when `modules.programs.ai.skills` is an attribute set.";
}
