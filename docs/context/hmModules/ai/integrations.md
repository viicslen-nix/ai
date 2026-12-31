# CONTEXT

Background for the `modules.programs.ai` integrations — the mcp-gateway
backend translation and the settings it leaves alone.

## `mcp-gateway.nix` — `toBackend`

mcp-gateway takes a single shell-ish `command` string (split with shlex), not
command+args, and calls the remote transport `http_url`. Remote endpoints
default to Streamable HTTP unless the URL names the legacy `/sse` transport —
with `streamable_http` off the gateway opens an SSE GET handshake instead, which
every `/mcp` endpoint rejects, and the backend silently never connects. The
computed attrs come first in the merge so anything set on the server itself
still wins.

## `mcp-gateway.nix` — `meta_mcp.warm_start`

Deliberately left unset: an empty list means *every* backend is warm-started,
which is what a browser-OAuth backend needs (its consent handshake runs at
startup instead of stalling the first tool call). Naming backends there would
narrow warm-start to just those.

## `mcp-gateway.nix` — `MCP_GATEWAY_CONFIG`

`list`/`get`/`add`/`remove`/`doctor` each carry their own `-c`, defaulting to a
cwd-relative `gateway.yaml`; only `serve` falls back to
`~/.config/mcp-gateway/gateway.yaml`. This env var is the one knob that points
all of them at the generated config from any directory.

## `mcp-gateway.nix` — `requestTimeout`

Two limits cut a slow backend call, and the client's fires first. The gateway's
`server.request_timeout` defaults to 30 s; Claude Code gives an HTTP MCP server
60 s to start answering each request and aborts with `The operation timed out.`
The gateway logs neither outcome, so the call simply never completes in its
journal. A build123d render took longer than that while still writing its PNG.

`requestTimeout` sets both, Claude Code's 10 s longer so the gateway's own
error is what the agent sees. Claude Code's value is its per-server `timeout`
(ms) on a `programs.claude-code.mcpServers` entry, not on `programs.mcp`, whose
free-form keys reach every harness's config.

## `mcp-gateway.nix` — `cache.enabled = false`

mcp-gateway caches every tool result for 60 s, keyed by server, tool and
arguments, whatever the tool does. A checker called twice on the same path
returned its first verdict after the file had changed, and the same goes for any
tool whose answer depends on state (a CAD session, an inbox). The
cache only saves repeat calls, which agents rarely make on purpose; a consumer
can still turn it back on through `settings`.

## `openwiki.nix` — why an integration, not its own module

OpenWiki's `integrations install <host>` does exactly two things: add an
`openwiki mcp --host <host>` stdio server to the host's MCP config, and copy
`integrations/openwiki/SKILL.md` into its skills directory. Both of those are
already `modules.programs.ai`'s job, and its writes land in `~/.claude.json` /
`~/.claude/skills`, which this repo owns and overwrites on activation — so the
installer would be undone every rebuild. Declaring the pair here fans it out to
every enabled CLI for free. The CLI itself (`openwiki --init`, `visualize`) is
an ordinary package and carries no configuration, so it needs no module of its
own; the integration puts it on `PATH`.

## `browser-harness.nix` — the skill ships inside the wheel

browser-harness packages its `SKILL.md` as package data, so the skill comes
from the installed package, not from a vendored copy or an input, and moves
with a bump of the package.

The MCP server runs on nixpkgs' `mcp` 1.x. Upstream pins `mcp==2.1.1`, which
needs `httpx2` and `mcp-types` that nixpkgs lacks, but the server uses only
the FastMCP surface 2.x renamed to `MCPServer`, so the package rewrites that
one import.

`headless` exists because browser-harness never launches a browser: it
attaches to one that is already running, found through `BU_CDP_URL` or
a `DevToolsActivePort` file in a known profile. So headless means a separate
Chromium, run as a user service. It uses its own `--user-data-dir`, which is
also what avoids Chrome's "Allow remote debugging?" prompt, shown only on
the default profile. The MCP backend and jev are pointed at it; the shell CLI
keeps your real browser. Each sets its own `BU_NAME`. Otherwise they would
share the `default` daemon, and whichever side started that daemon first would
decide which browser every side drives.

The browser runs only while something uses it, since it holds about 1 GB.
`browser-harness-cdp.socket` listens on `port`, and the first connection
starts `systemd-socket-proxyd`, which pulls in the Chromium unit on
`port + 1`. Chromium's `/json/version` builds its websocket URL from the
request's `Host` header, so clients keep talking through the proxy. The
Chromium unit's `ExecStartPost` waits for the port to listen, because the
proxy forwards the first connection as soon as that unit is up. Shutdown is
a chain. A daemon holds its CDP websocket for as long as it lives, so the MCP
backend and jev set `BH_IDLE_TIMEOUT` (`idleTimeout`) and their daemons exit
after that long without a request. A minute after the last connection
closes, the proxy exits, and `StopWhenUnneeded` stops Chromium. The daemons
do not use `BH_OWNS_BROWSER`, which would make them `Browser.close` the
browser themselves: systemd keeps it running while another client is still
connected. A CLI daemon without `BH_IDLE_TIMEOUT` keeps the browser alive
until someone runs `--reload` on it, which the skill notes ask agents to do.
Verified with throwaway units: a cold start took 0.5 s, and Chromium stopped
34 s after a run with a 15 s daemon timeout and a 20 s proxy timeout.

The headless profile starts logged out of everything, so `browser-harness-profile`
(the "Browser Harness Profile" desktop entry) opens that same profile in a
window to log in or manage sessions. Chromium locks a profile to one instance,
so the launcher stops the socket, the proxy and Chromium, runs the window
directly on the public port, and starts the socket again when the window
closes. Agents keep working while it
is open — their daemons reconnect to the same port. A second launch only adds a
window, guarded by a `flock`: letting it stop and restart the service would
start a headless Chromium against the locked profile and burn the unit's
restart limit. The launcher's profile path restates the unit's `%D`, so the two
must move together. Verified end to end: a jev run completed through the
window, and closing it brought the headless service back.

Nothing finds your real Vivaldi anyway: browser-harness only probes Chrome,
Chromium and Edge profile directories for `DevToolsActivePort`.

## `agent-desktop.nix` — a private compositor, not a niri workspace

Agents testing GUI apps used to open windows on the real niri session, which
stole focus. On top of that, `screenshot-window` only showed a current frame
while the window stayed in view. niri can open a window unfocused on another
workspace, but it cannot send input to a window that is not focused, and a
window off screen stops redrawing. So each agent desktop is its own headless
sway (`WLR_BACKENDS=headless`): its windows, focus and input never touch niri.

- **Isolation.** The template unit `agent-desktop@<name>` unsets the real
  session's `WAYLAND_DISPLAY`/`DISPLAY`/`NIRI_SOCKET`, or sway would nest into
  niri. sway runs under `dbus-run-session`, so a D-Bus single-instance app
  (Ghostty, GApplication) opens its own window instead of handing off to the
  user's running copy. Verified with the user's Ghostty open. Lock files in
  the config directory are not covered; `run --fresh` swaps the
  `XDG_*_HOME` directories for that. `dbus-update-activation-environment`
  (never `--systemd`, which would point the user's own services at the agent
  desktop) gives portals started on that bus the agent's display. Without it,
  `xdg-desktop-portal-gtk` exits on start.
- **`run --user-bus` turns portals off.** An agent passed the user's session
  bus into a Wails/GTK4 app so it could read its token from the keyring, and
  the app's folder chooser opened on the user's real screen: GTK4 routes it
  through xdg-desktop-portal on whatever bus it has, and the user's portal
  draws on the user's session. `GDK_DEBUG=no-portals` (GTK4) and
  `GTK_USE_PORTAL=0` (GTK3) make GTK draw its in-process chooser, which then
  showed up inside the agent desktop and worked. On the private bus portals
  draw inside the agent desktop, so the flag only applies with `--user-bus`.
- **Apps run in scopes, not services.** `run` uses `systemd-run --scope` so the
  app keeps the agent shell's environment (dev shells, cwd). `PartOf` the
  desktop unit makes `down` take them along. Chromium ignores SIGTERM once its
  X server is gone, hence `TimeoutStopSec=5`.
- **Keyboard: wtype. Pointer: vncdo through wayvnc.** A headless sway has no
  pointer device, so the seat never advertises a pointer and
  `swaymsg seat - cursor …` moves a cursor no client sees (verified: clicks
  did nothing). wayvnc adds a virtual pointer for each VNC connection, so
  pointer commands drive `vncdo` against it. `vncdo capture` hangs against
  wayvnc, so screenshots stay on grim. wtype loses a lone key sent right after
  it uploads its keymap; `-s 100` fixes that.
- **One idle VNC connection stays open (`_hold`).** wtype and vncdo each remove
  their virtual device when they exit. When that was the seat's last keyboard,
  sway dropped the capability and the focused window got `wl_keyboard.leave`,
  so every `key` or `click` ended in a blur: popovers and text fields closed
  between commands, and agents "fixed" apps that were fine. A second connection
  keeps one keyboard and one pointer on the seat (verified with `wev` and a
  Chromium page: no leave across separate commands). It runs inside sway, so it
  ends with the unit's cgroup. It costs about 45 MB and no CPU. `_ready` waits
  up to about 5 s for both devices, then lets `up` return without them.
- **`input` exists because agents bypassed the CLI.** Gestures it could not
  express made them dig `vncdo` and a port out of the script, and one session
  drove another session's desktop that way. wayvnc still releases a held button
  when its connection closes, so a gesture has to fit in one command. The skill
  sends drags there too: vncdo's own `drag` step, which the `drag` command uses,
  moves 1 px per 0.2 s.
- **Watching.** wayvnc listens on loopback from port 5960 up (macos-vm uses
  5900 + display). `-R` stops a viewer window resize from changing the agent's
  resolution. The viewer is view-only unless `--interact` is passed.
- `nixpkgs-wayland`'s overlay replaces sway, wlroots and wayvnc on desktop
  hosts, so a bump of that overlay can rebuild them from source.

## `jev.nix` — a key-file wrapper, not an `EnvironmentFile`

jev is a CLI you launch, not a unit, so there is no systemd to hand an
`EnvironmentFile` to. The wrapper reads bare-key files at launch, which is
also what lets the text model reuse an existing bare key (CLIProxyAPI's)
instead of a second dotenv secret. `XDG_RUNTIME_DIR` is re-derived because
home-manager's agenix paths are the literal `${XDG_RUNTIME_DIR}/agenix/<n>`.

With browser-harness's `headless` enabled, the wrapper points jev at it
(`BU_CDP_URL`, `BU_NAME=jev`, both overridable from the environment). The real
browser was the default before, and it meant a visible Chrome launch plus an
"Allow" click on every fresh connection; jev's inspector shows its own
screenshots, so it needs no window.

The text helper is any OpenAI-compatible endpoint. jev sends
`response_format: json_object` but rejects anything that is not bare JSON, and
not every provider enforces the former: through CLIProxyAPI, Claude Haiku 4.5
answers inside a ```` ```json ```` fence and every `TYPE_TEXT` fails, while
Sonnet 4.6 and 5.5 answer bare in about a second.

The TypeSafe skill (`typesafe-ai`) rides with the jev integration because it
is only useful where TypeSafe is. It comes from the `typesafe-skills` input, which
is `flake = false`. Upstream ships it as a Claude plugin and through
`npx skills add`, but both install imperatively. The plugin route writes
`settings.json`, and the npx route writes into skill directories home-manager
owns, so the next activation drops either one. The repo is a few KB and holds
only skills, which makes an input the right shape. `just update-subflake ai`
bumps it.

## `orca.nix` — vendored, not an input

Orca's skills are small discovery stubs, one `SKILL.md` each. They pick the
right executable (`orca-ide` on Linux outside an Orca terminal, never bare
`orca`, which is the GNOME screen reader) and fetch the full guide from the
installed app with `skills get <name>`. So all eight together are a few hundred
lines. The repo they live in is ~870 MB of Electron, mobile and cloud code, and
a `flake = false` input would copy all of it into the store. They are vendored
with `just vendor-integration-skills orca stablyai/orca --all` into
`content/integrations/skills/orca`, not into `content/skills`: that directory is
the always-on profile set, and these stubs are dead weight without Orca
installed. `update-skills` and `skills` find the directory from the
`github-repo` metadata `gh` writes, so a later integration's vendored set needs
no recipe edit.

The guides are version-matched to the installed app, and the stubs only
resolve them. A bump of the vendored stubs therefore matters less than keeping
Orca itself current. That is why the integration installs the app too, from
`llm-agents`: it moves with `just update-ai` (the root pin, which `ai`
follows — `update-subflake ai` alone leaves it), and it is built in
numtide's cache. The package also ships a `bin/orca` CLI shim, which collides
with the GNOME screen reader's `orca` if both end up in one profile.

## `print3d.nix` — free, local 3D-printable models

MCP servers for designing printable models. Everything is free and local: the
paid generators (Meshy, Tripo) only open their APIs on paid plans. The GPU
service the organic half drives is the consumer's job; the nixos repo runs it
as the `comfyui` container.

**Functional parts.** build123d-mcp designs parametric parts in code
(build123d/OCP) and checks them (`measure`, `analyze_printability`, `export`
to STL/STEP). Loupe reviews the STLs independently (watertightness, wall
thickness, overhangs, contact sheets); its `slice` tool hardcodes macOS Bambu
Studio paths and does nothing on Linux.

Neither runs from nixpkgs, which has no build123d, cadquery or OCP. Both run
through `uv` from PyPI manylinux wheels, which need nix-ld (or a non-NixOS
host) for their native libraries. VTK renders headless via EGL with no
`DISPLAY` and no Xvfb.

Loupe is fetched as a wheel and put on `PYTHONPATH` instead of launched with
`uvx loupe-cad`, because nixpkgs' `mcp` is 2.x while Loupe pins `mcp<2`, and
under `uvx` every tool fails with `The project directory … is inside the cache
directory`: Loupe runs its bundled scripts with `uv run <script>.py`, and uvx
unpacks them into uv's cache. From a store path they run fine.

**Organic models.** Comfy-Org's `comfy-mcp` drives a ComfyUI at `comfyUrl`. It
wraps `comfy-cli`, which is not a dependency of `comfy-mcp`, so the launch
passes it with `--with`. Its model download tools write to a local ComfyUI
workspace, not into a container. Its partner-model tools spend Comfy credits
only after `auth_login` and with `confirm_spend`.

**Slicing.** `orcaslicer-mcp` (the packages flake) drives a running
OrcaSlicer 2.5 through its MCP plugin, which the user installs once from Orca's
Plugins menu; nothing here can. It ships its own skill, `orcaslicer-mcp`.

The servers are pinned to exact versions; bump them by hand. build123d-mcp's
version also names the wheel its skills come from, so one bump moves both.

**Skills.** build123d-mcp ships `b123d-modeling`, `b123d-edit` and `b123d-repair`
inside its wheel and installs them with an `install_skill` tool that writes into
each project's `.claude/skills`. The integration reads them from the pinned wheel
instead (`b123d-drawing` is deprecated upstream and left out). Their only
Claude-specific syntax, `[SEND: …]`/`[ASK: …]`, does not occur in these three, so
every harness gets them verbatim.

`make-printable` is ours, written after a first model passed every automated
check yet had a claw root hanging beside the band and a shoulder stub inside a
stone seat. Both parts fused into one valid solid, so neither `validate()` nor
Loupe can see them; seating checks and views from below do. Its Mesher rule is
measured: on that model, `export_stl()` and the server's `export()` both wrote 24
non-manifold edges (vertices under 1 µm apart at sphere poles) that Loupe reports
as NOT WATERTIGHT, while `Mesher` wrote the same solid watertight.
