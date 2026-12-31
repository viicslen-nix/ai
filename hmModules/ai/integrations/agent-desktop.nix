{
  lib,
  cfg,
  pkgs,
  osConfig,
  isAttrs,
}:
with lib; let
  ad = cfg.integrations.agent-desktop;

  cli = pkgs.writeShellApplication {
    name = "agent-desktop";
    runtimeInputs = with pkgs; [sway dbus wayvnc vncdotool grim wtype jq tigervnc iproute2 util-linux coreutils gnused gnugrep systemd];
    text = builtins.readFile ./agent-desktop.sh;
  };

  skill = ''
    ---
    name: agent-desktop
    description: Run, test, review or screenshot a desktop GUI app (Wayland or X11, GTK, Qt, Electron, Tauri, a native window) in a private headless desktop instead of the user's screen. Use whenever a task needs a GUI window opened, clicked, typed into or looked at. Not for web pages, which go through a headless browser.
    ---

    # agent-desktop

    Never open a GUI window on the user's own session: it steals their focus,
    and they are working on that screen. `agent-desktop` gives you a headless
    desktop (sway, 1920x1080, scale 1) of your own. Nothing in it reaches the
    user's screen, keyboard or mouse; they can watch it read-only with
    `agent-desktop view <name>`.

    ## Workflow

    ```bash
    agent-desktop up my-worktree                       # see the naming rule below
    agent-desktop run my-worktree -- ./result/bin/app  # detached; prints its log path
    agent-desktop windows my-worktree                  # wait until the window is listed
    agent-desktop shot my-worktree                     # prints the PNG path; read it as an image
    agent-desktop click my-worktree 640 400
    agent-desktop type my-worktree 'hello'
    agent-desktop key my-worktree Return ctrl+s
    agent-desktop down my-worktree                     # always, when done
    ```

    - Name the desktop and its temp directory after your worktree folder plus a
      short random suffix, for example `my-worktree-7f3a`, in letters, digits,
      `-` and `_` only. Other sessions run at the same time, and a shared name
      means clicking in their window or deleting their files.
    - Coordinates are screenshot pixels, top-left origin. A single window fills
      the output, so its title bar takes the top few pixels.
    - Also `dclick`, `scroll <x> <y> up|down [steps]`, and `size <name> 1280x800`
      to test another resolution.
    - A gesture with several steps, every drag included, is one `input` command.
      It takes `vncdo` steps and finds this desktop's port; never call `vncdo`
      yourself:

      ```bash
      agent-desktop input my-worktree move 200 300 mousedown 1 pause 0.2 move 300 300 move 400 300 pause 0.2 mouseup 1
      ```

      A button or key still down when the command ends is released. To see the
      middle of a gesture, add a `pause 3` there, run it in the background and
      take a `shot` meanwhile.
    - The pointer stays where the last command left it, so what it hovers shows in
      later screenshots. `hover <name> <x> <y>` moves it and screenshots in one go.
    - `exec <name> -- <cmd>` runs a command against the desktop in the
      foreground, with `swaymsg`, `grim` and `wtype` on `PATH`: for example
      `exec my-worktree -- swaymsg '[app_id="foo"] floating enable'`.
    - `run` goes through your shell's environment, so dev-shell tools and the
      working directory carry over. Apps get the desktop's own Wayland socket,
      X display and D-Bus session bus.
    - An app the user already has open can still hand your launch over to their
      copy, through a lock file or socket in its config directory. The sign is
      that `windows` never lists it. Then pass the app's own profile flag
      (`--user-data-dir=…` for Chromium and Electron), or `run <name> --fresh`, which
      gives it empty `XDG_*_HOME` directories that `down` deletes.
    - The app gets the desktop's private D-Bus, so it cannot reach the user's
      keyring (Secret Service). If it needs that, use `run <name> --user-bus`,
      never `env DBUS_SESSION_BUS_ADDRESS=…` yourself: on the user's bus,
      xdg-desktop-portal draws file choosers (and print, screenshot dialogs) on
      the **user's real screen**. `--user-bus` also sets
      `GDK_DEBUG=no-portals GTK_USE_PORTAL=0`, so GTK draws its own dialogs
      inside the desktop. Notifications and opened URLs can still land on the
      user's session, so pass the user's bus only when the app needs it.
    - If anything may have appeared on the user's screen, stop it at once
      (`systemctl --user stop <scope>`, the scope `run` printed) and tell the
      user.
    - An unwrapped nix GTK binary (a raw dev build, not `./result/bin/app`)
      aborts on its first file chooser with `No GSettings schemas are
      installed`. Launch it through the nix wrapper or the project's dev shell,
      or point `XDG_DATA_DIRS` at the gtk4 it links (append a
      `gsettings-desktop-schemas` store path if the log names another schema):

      ```bash
      G=$(ldd ./bin/app | grep -om1 '/nix/store/[^/]*gtk4-[^/]*')
      agent-desktop run my-worktree -- env XDG_DATA_DIRS="$(echo "$G"/share/gsettings-schemas/*):/run/current-system/sw/share" ./bin/app
      ```

    - App output goes to the log path `run` printed. Read it when a window never
      appears.
    - `down` stops the desktop and every app started in it. Desktops do not
      stop on their own when your session ends; `agent-desktop list` shows what
      is still running.
    - If the user asks to see what you are doing, tell them
      `agent-desktop view <name>` (add `--interact` to take control).
  '';
in {
  skills.agent-desktop = skill;

  context = ''
    Never launch a GUI app on the user's desktop session. Test, review and screenshot desktop apps inside `agent-desktop` (see the agent-desktop skill).
  '';

  options = {
    agent-desktop = {
      enable = mkEnableOption (mdDoc "`agent-desktop`, private headless desktops agents test GUI apps in, and its skill");

      viewerEntry.enable =
        mkEnableOption (mdDoc "an \"Agent Desktop\" launcher entry that watches every running agent desktop")
        // {
          default = attrByPath ["services" "graphical-desktop" "enable"] false osConfig;
          defaultText = literalExpression "osConfig.services.graphical-desktop.enable or false";
        };
    };
  };

  config = mkIf ad.enable (mkMerge [
    {
      home.packages = [cli];

      systemd.user.services."agent-desktop@" = {
        Unit.Description = "Headless agent desktop %i";
        Service = {
          ExecStart = "${getExe cli} _session %i";
          ExecStopPost = "${pkgs.coreutils}/bin/rm -rf %t/agent-desktop/%i";
          # The user manager carries the real session's variables; sway would nest into it.
          UnsetEnvironment = ["WAYLAND_DISPLAY" "DISPLAY" "SWAYSOCK" "NIRI_SOCKET" "HYPRLAND_INSTANCE_SIGNATURE"];
          Environment = ["WLR_BACKENDS=headless" "WLR_LIBINPUT_NO_DEVICES=1" "XDG_CURRENT_DESKTOP=sway" "XDG_SESSION_TYPE=wayland"];
        };
      };
    }

    (mkIf ad.viewerEntry.enable {
      xdg.desktopEntries.agent-desktop = {
        name = "Agent Desktop";
        genericName = "Watch agent desktops";
        comment = "Watch every running agent desktop in a view-only VNC viewer";
        exec = "agent-desktop view";
        icon = "preferences-desktop-remote-desktop";
        terminal = false;
        categories = ["Development"];
      };
    })
  ]);

  warnings =
    optional (ad.enable && !(isAttrs cfg.skills))
    "`modules.programs.ai.integrations.agent-desktop.enable` adds the agent-desktop skill only when `modules.programs.ai.skills` is an attribute set.";
}
