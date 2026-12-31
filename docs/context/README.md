# CONTEXT

AI harness configuration, extracted from the nixos repo so it can run on a
machine that does not have that config. It absorbed the old `opencode`
subflake wholesale — the v1 and v2 home-manager modules, the `opencode-web`
NixOS service, the two package builders, and the shared agent/skill markdown.

## Why `aiInputs`, not `inputs`

home-manager's `extraSpecialArgs` **wins over** `_module.args`. The nixos repo
passes its own `inputs` there, so a module here that asked for `inputs` would
silently receive the consumer's input set instead of this flake's. It only
surfaced at all because the rename removed the root's `opencode` input and the
lookup started failing; with a name the consumer happens to share, it would
have resolved to the wrong flake in silence.

Every module in this flake therefore takes `aiInputs`, and both
`homeManagerModules` and `nixosModules` set `_module.args.aiInputs`. The NixOS
side needs it just as much — `nixos.nix` builds its default package with it.

`_module.args.aiInputs` lives in one keyed module (`viicslen-ai:args`) that the
others import, because the option is unique: defining it in each of the four
wrappers is four conflicting definitions, not one.

The wrappers carry a `key` for the same reason the nixos repo's discovery does:
two presets import the same module, and the module system dedupes only by key.

## opencode v1 keeps its own nixpkgs

opencode's `nix/node_modules.nix` is a fixed-output derivation whose hash lives
in upstream's `nix/hashes.json`, computed by their CI with the bun of *their*
pinned nixpkgs (bun 1.3.x, matching `packageManager`). With
`inputs.nixpkgs.follows = "nixpkgs"` the derivation ran our bun 1.4.2 and
produced different bytes, so every host rebuild died on a `node_modules` hash
mismatch, taking `opencode1`, `op1` and `oh-my-opencode` with it. It had only
worked before because the two buns happened to agree.

Dropping the follows costs a second nixpkgs (eval and v1's closure) but keeps
the hash upstream's to maintain. Overriding `hash` instead would mean hand-
editing it on every bump. The overlay (`overlays.default`) still builds with
whatever nixpkgs it is applied to, so use `inputs.opencode.packages`, never
`pkgs.opencode`.

## What the extraction cost

Two `mkEnabledOption` calls became `mkEnableOption … // {default = true;}`.
That helper comes from the nixos repo's extended `lib`, and nixpkgs advises
against extending `lib` in modules meant to be shared — a consumer that did not
extend the same way would fail on an undefined variable. `mkDefaultAttrs` was
already shadowed locally in the ai module; `opencode2.nix` now defines it too.
Nothing else here reaches for the extended lib, so consumers need no
`lib.extend`.

## `programs.opencode.package` changed, deliberately

It used to resolve to the seeding wrapper, not the opencode binary — but only
by accident. Inside the old subflake `inputs.opencode` meant upstream
`anomalyco/opencode`; evaluated as a host module it meant the *root's* input of
that name, which was the subflake itself, whose `packages.default` is the
wrapper. Two different bindings of the same name, and which one you got
depended on who was evaluating.

It is now unambiguously the upstream binary. On a home-manager host that is
equivalent: the wrapper only copied config files that were absent, and
home-manager has already symlinked all 77 of them, so it was a no-op. Restoring
the old shape is not possible cleanly either — the `opencode` *package*
evaluates this module to harvest its config, so defaulting the option to that
package is an infinite recursion.

The seeding behaviour is what `mkHarness` replaces, with a sync step that diffs
and confirms rather than skipping silently.

## `pkgs.local` is not available here

`hmModules/claude-code` used to read `pkgs.local.ccstatusline`, which resolved
only because `useGlobalPkgs` hands the consuming host's `pkgs` in. Anything
reached that way breaks the moment another consumer imports this flake.
It is now `aiInputs.packages.packages.${system}.ccstatusline` — the packages
flake is a real input here, so nothing depends on the consumer's overlay.

## Where skills come from, and in what order

`modules.programs.ai.skills` is three layers, last wins:

1. `upstreamSkills` — taken verbatim from `github:mattpocock/skills` via
   `selectFromInput`, curated by name because that repo carries more than we
   want (`in-progress/`, `misc/`, `deprecated/`).
2. `patchedSkills` — the same upstream skills with the local edits in
   `content/skill-patches` rewritten in, so a bump of `mattpocock-skills` keeps
   flowing and a reword that moves an anchor fails the build instead of
   silently reverting.
3. `mkSkillAttrSet ../content/skills` — a local directory, which shadows either
   of the layers above outright. It also holds the vendored collections
   (`just vendor-skills`), which are plain checked-in
   skills as far as this is concerned.

One upstream path is worth remembering: `writing-for-agents` was renamed from
`writing-great-skills` and had its `GLOSSARY.md` split into `SKILL-MECHANICS.md`
(mattpocock/skills 1fc6573e), so the key here changed with it. And
`resolving-merge-conflicts` was deleted upstream outright (mattpocock/skills
#1120): a curated path that disappears fails the eval inside `selectFromInput`
with a trace that never names the skill, so after a bump that breaks, diff the
list against `find skills -name SKILL.md` in the new rev first.

### Renaming a skill without patching every caller

`content/skills/review-code` is a fork of upstream `code-review`, and upstream
skills (`implement`, `implement-spec`, `tdd`) call it by its old name. A
`patchSkill` per caller would have to track every new mention upstream adds,
and it returns a string, which drops `tdd`'s sibling `tests.md`/`mocking.md`.
`modules.programs.ai.skillRenames` (`builders/renameSkills.nix`) instead
rewrites `` `old` ``, `"old"` and a word-initial `/old` across the whole merged
set, after the integrations are added. A bare `/old` was tried first and
rewrote vendored metadata (`github-path: skills/orchestration`), so a slash
counts only after a space, a backtick or a newline. A directory skill whose
`SKILL.md` changes is copied
into a `runCommandLocal` with the new `SKILL.md`, so its other files survive.
That costs no IFD, because every target's `pathIsDirectory` is guarded by
`isPath`, and a derivation is path-like without being a path. Store-path
*strings* (integration skills that point into a package) are left alone:
reading one at eval time would be IFD.

### Namespaces follow Claude Code plugins

A namespace — an integration with more than one skill
(`integrations.<name>.skillNamespace`), or a collection listed in `skillNamespaces` —
is laid out the way Claude Code namespaces a plugin. Claude gets one plugin per
namespace, so Orca's `orca-cli` is `/orca:cli` and stitch's `stitch-loop` is
`/stitch:loop`: the short name drops an upstream `<ns>-` prefix. Every other
harness has no plugin concept and gets the same skills flat, `orca-cli` and
`stitch-loop`, which is also how Superset's own installer splits it
(`superset:browser` for Claude, `~/.agents/skills/superset-browser` elsewhere).
Single-skill sets (mempalace, openwiki, browser-harness, jev, plan-it) stay
flat everywhere: a plugin of one only adds a prefix.

Each view gets its own rewrite of the bodies: frontmatter `name:` is set to
the short or flat name (replacing whatever was there, `stitch::x` included),
`ns:x` and the flat name are rewritten to that view's form, and `../old/`
links follow the directory rename. A *bare* old name is rewritten only when it
is hyphenated. Superset's skills are `setup`, `page`, `browser`, `plugins`, and
rewriting `` `setup` `` or `"setup"` everywhere corrupted prose and, in
Superset's own `setup` skill, a `"setup": [...]` JSON example.

A namespace in `manualNamespaces` gets `disable-model-invocation: true` in
every member, so Claude Code keeps the descriptions out of the session while
`/stitch:loop` still works. Stitch is there because its 11 descriptions loaded
everywhere and no agent used one in December 2026; its tools come from the
gateway on demand. The rewrite adds the line because vendored `SKILL.md` files
are overwritten by the next update.

The plugins load through `CLAUDE_CODE_PLUGIN_DIRS` in the generated
`settings.json` `env` (Claude Code 2.1.280+, loaded as `<ns>@inline`), never by
linking them under `skills/`. opencode v2 scans `~/.claude/skills` with
`{*.md,**/SKILL.md}` and keys a skill by its parent directory, so a plugin
there would add `doctor`, `page`, `cli` and the rest to opencode as skills of
their own, and opencode has no switch to turn that scan off. A settings `env`
value also reaches every launch path — Superset, Orca, `nix run .#claude` —
which a wrapper around the HM-owned package would not. An `@inline` plugin
outranks a skills-directory one of the same name, so the plugin Superset's app
provisions into `~/.claude/skills/superset` shows as "Not loaded" instead of
doubling up.

The members are re-keyed to their flat name *before* the merge with the plain
skills, so a user skill that shares an integration's upstream name is never
swept into the rename, and a remaining collision fails the eval.
`skillRenames` runs last, in both views.

Superset's skills are vendored into `content/integrations/skills/superset`,
pinned to the `cli-v<version>` tag of the superset-cli package: that package
ships the same plugin, but listing a built package's directory at eval time is
IFD, and the repo is too large to take as an input. open-code-review's are
pinned the same way, to its `v<version>` tag. Both integrations warn when the
pin and the CLI disagree, which is why `update-skills` re-pins a pinned skill
to the newest stable release sharing its tag prefix instead of `--unpin`ning
it: an unpinned skill follows the default branch, ahead of any release the CLI
package can be on, and the integrations' version check reads the pin.

The option merges across definitions, so a consumer adds its own skills rather
than replacing these — which is how the nixos repo layers in the skills that
describe infrastructure not worth publishing.

browser-harness's skill comes out of its built package, so it cannot go through
`patchSkill`: that `readFile`s the source at eval time, which on a package
output is IFD. The integration instead `cat`s the upstream `SKILL.md` and an
"On this machine" section together in a `runCommand`. That section exists
because an agent once started its own Chromium per task under a fresh
`BU_NAME`, closed each browser and moved on: in 0.1.13 a named daemon exits
only on an explicit shutdown, never when its CDP connection drops, and it
re-parents to the user's systemd, so 19 of them sat idle for up to a week.
Upstream's skill only says to stop *cloud* daemons. Ours points agents at the
shared headless browser and has them `--reload` every name they start.

## ponytail is a plugin where one exists, skills and a ruleset elsewhere

Ponytail's effect is its ruleset being active every turn, which its plugins do
with hooks: Claude Code (marketplace plugin, which also adds the band above the
prompt and the mode flag) and opencode (the npm plugin, v1 and v2). A skill only
loads when the model decides to, so where a plugin exists the integration
installs that and nothing else. The integration declares them in
`nativeTargets`, and `hmModules/ai/default.nix` drops its skills and context
for exactly those targets: Claude's `ponytail:*` skills would otherwise clash
by name with the marketplace plugin's.

Codex is also native, and Nix owns all of it even though upstream's install is
two CLI commands and an interactive `/hooks` review. `config.toml` is a store
symlink, so nothing codex writes there would persist. The integration therefore
declares what the commands would have written: a `local` marketplace pointing
at the pinned source, `plugins."ponytail@ponytail".enabled`, and a
`hooks.state` `trusted_hash` per hook. The plugin root itself is copied into
`plugins/cache/ponytail/ponytail/<version>` by an activation step, because codex
reports a symlinked root as "not installed" and a symlink farm as installed
with no hooks. The trust hash depends only on the hook's declaration: it is
codex's `hook_hash`, a sha256 of the normalized hook (event name, matcher, one
handler with `timeout` defaulted to 600 and `async` to false) as sorted, compact
JSON. That is exactly `builtins.toJSON`, so `ponytail.nix` computes every hash
at eval time from the hooks file the plugin manifest names. This was verified
against the hashes codex's app-server reports (`hooks/list`). If codex changes
the identity, or ponytail adds a `SessionEnd` hook (codex clamps its timeout,
and `ponytail.nix` does not), the hook shows as modified in `/hooks` and codex
skips it. Newer codex also pins a hash of the whole plugin bundle. An approval
without that hash is migrated by writing the current bundle as the baseline in
`<CODEX_HOME>/.hook-trust/`, so a ponytail bump may then need one `/hooks`
review.

Every other harness (copilot, antigravity, pi) has no hook we can wire
declaratively, so it gets the six skills plus ponytail's compact `AGENTS.md`
appended to the global context, which is upstream's own instruction for
harnesses without hooks. Copilot and pi do have ponytail plugins, but those
are installed by a CLI command and Nix cannot own them.

Everything comes from the `ponytail` `flake = false` input, which is bumped
with the rest by `just update-subflake ai`. That covers the skills, the
ruleset, the codex plugin source and its trust hashes. Codex needs the whole
repo in the store anyway, so vendoring the skills separately would only add a
second pin to keep in step. The opencode plugins go through
`settings.plugin(s)`, not the `plugin(s)` option: the module overwrites the
settings list with the option's.

`defaultMode` is merged into `$XDG_CONFIG_HOME/ponytail/config.json` at
activation instead of linked, because ponytail's `/ponytail default <mode>`
writes that file back. A runtime change therefore holds until the next
activation. The file is used rather than `PONYTAIL_DEFAULT_MODE`, which only
reaches harnesses started from a login shell.

The marketplace plugin is not pinned, and Claude Code does not auto-update
third-party marketplaces: it sat on 4.8.4 until `claude plugin update
ponytail@ponytail` ran by hand.

## `profile` is on once imported, and holds no credentials

Importing the `profile` module is the opt-in: `modules.programs.aiProfile.enable`
defaults to true, so the consumer never has to repeat itself. It used to default
to false, and a host lost the whole set, gateway included, when the one `enable`
line was dropped from its preset during an unrelated edit. The failure showed up
as an `mcp-gateway.service` with no `ExecStart`, because the consumer's
`EnvironmentFile` override was all that was left of the unit. Set it to false to
import the module without the opinions.

It turns on the opinionated set: the skills
and commands above, the claude-code marketplaces and plugins, and the three MCP
backends that authenticate with OAuth or not at all. Playwright is a fourth,
behind `aiProfile.playwright.enable` and off by default: every session's
`@playwright/mcp` launches its own Chromium, while browser-harness gives agents
one shared headless browser. Anything needing a secret
is the consumer's. `aiProfile.remoteMcps.enable` drops the three remote
backends for a consumer whose shared gateway already serves them: the nixos
repo's presets reach them, signed in once per account, through Bifrost.

The OAuth backends pin `oauth.callback_port`, through
`integrations.gateway.settings.backends` rather than `mcps`: `mcps` is shared
with every harness (pi forwards its whole `oauth` block), and the key is
mcp-gateway's alone. Without it mcp-gateway binds a
random loopback port per authorization, but it caches the dynamically
registered `client_id` in `oauth/<hash>_client.json` (see below) forever.
Context7's Clerk server matches the redirect URI exactly, so every flow after
the first failed with "`redirect_uri` does not match any of the OAuth 2.0
Client's pre-registered redirect urls". The gateway only purges a cached client
on `invalid_client`, so it never recovered on its own. Changing a port means
deleting that backend's `_client.json` so it re-registers.

mcp-gateway's state (OAuth tokens and clients, usage, transparency log,
plugins) has no configurable location. Every path is `dirs::home_dir()` joined
with `.mcp-gateway`, and `MCP_GATEWAY_CONFIG_DIR` only moves `version.stamp`
and upgrade backups. So the unit runs with `HOME=%S/mcp-gateway`, and the state
lands in `$XDG_STATE_HOME/mcp-gateway/.mcp-gateway`. Stdio backends inherit
the gateway's `HOME`, so `toBackend` gives each of them the real one back
through its `env` block. Backend `env` is applied last, so a server's own
`env.HOME` still wins. The gateway's own `~` resolves there too, so a `~` path
in its settings (e.g. `env_files`) must be spelled out absolute. Patching the paths was the alternative, but it means
building the Rust package from source on every bump.

## What each target can actually take

The fan-out is not uniform — the harnesses expose different option surfaces,
and a target only forwards what its module accepts:

| | context | agents | commands | skills | mcp |
| --- | --- | --- | --- | --- | --- |
| claude-code | ✓ | ✓ | ✓ | ✓ | ✓ |
| opencode (v2) | ✓ | ✓ | ✓ | ✓ | ✓ |
| opencode1 | ✓ | ✓ | ✓ | ✓ | ✓ |
| github-copilot-cli | ✓ | ✓ | — | ✓ | ✓ |
| antigravity-cli | ✓ | — | ✓ | ✓ | ✓ |
| codex | ✓ | — | — | ✓ | ✓ |
| pi | ✓ | — | ✓ | ✓ | ✓ |

Each target is gated on an option *existing* (`hasAttrByPath`), never on a
module being imported, which is what lets a consumer take this flake with only
one harness installed and have the rest drop out silently. The probe attribute
differs per harness for the same reason the table does — codex has neither
`commands` nor `agents`, so `context` is what proves its module is loaded.

## `nix run <flake>#<harness>`

`mkHarness` evaluates a harness's home-manager modules against a throwaway user
(`runner`, `/tmp/runner`), harvests the `xdg.configFile` entries under that
harness's subdirectory, and emits a wrapper that reconciles them into the real
config dir before exec'ing the binary. The module is the single source of
truth: a host imports it through home-manager, and the package evaluates the
same file.

Each harness gets `hmModules/ai` and `hmModules/profile.nix` plus whatever else
it needs. `profile.nix` therefore has to gate its claude-code block on
`options.modules.programs ? claude-code` — a `mkIf` is not enough, because the
module system rejects an unknown option *path* before it looks at the
condition, and the opencode2 package imports no claude-code module.

Config travels; credentials do not. Every harness stores its auth in its data
directory, so a fresh machine gets the skills, agents and MCP wiring and then
asks you to log in.

### The gateway is off in a harness package

`profile.nix` turns on `mcp-gateway`, so every MCP server reaches a harness as
one `http://127.0.0.1:39400/mcp` entry. That address is a systemd user service,
which only home-manager installs, and a harness package's files are only used
where home-manager does not manage that harness — so a `nix run` harness was
pointing at a gateway that is never there. `mkHarness` forces the gateway off,
and the harness starts each server itself.

### grok and muse borrow the codex target

Neither has a home-manager module, so nothing writes their files. They are
evaluated as the codex target, and mkHarness's `files` hook maps what that
wrote (`.config/codex/skills`, `AGENTS.md`) and `programs.mcp.servers` onto
their own layout. That submodule fills every unset field with `null`, `{}` or
`[]`, which TOML cannot encode, so those are dropped first.

- **grok**: `GROK_HOME` takes `config.toml` (`[mcp_servers.*]`), `skills/` and
  `rules/AGENTS.md`. Its `GROK_CONFIG` overlay cannot add servers (an
  allowlist), and its Claude compatibility reads `~/.claude`, not
  `CLAUDE_CONFIG_DIR`. `startup_timeout_sec` is raised because uv fetches
  build123d's wheels on first start.
- **muse**: has no config-dir variable; its settings are always
  `$XDG_CONFIG_HOME/muse/settings.json`. `-c mcpServers.<name>=…` only
  overrides a server already listed there (a new name is an unknown key), and
  pointing `XDG_CONFIG_HOME` elsewhere would also move git's and gh's config
  for every command the agent runs. So the wrapper merges its servers into the
  real file with `jq`, leaving other keys alone. Skills are a per-run
  directory via `TBH_USER_SKILLS_HOME`. No global-instructions file was found
  for it.

### Profiles (`legacyPackages.<system>.profile.<p>`)

A profile is the harnesses T3 Code can drive (Claude, Codex, opencode, pi,
Copilot, Grok, Muse) again with one more module and their files synced to
`<destDir>-<p>`; opencode v1 is retired and T3 Code has no use for it. A directory of its own is not optional: on a home-manager host
the plain directory is managed, so `ai-sync` would stand down and the profile's
extra config would never land; elsewhere the two would overwrite each other's
symlinks on every switch. Antigravity is left out, since `agy` has no
config-dir variable to point elsewhere.

`profile.<p>` is the T3 Code launcher with the harness wrappers merged into it,
which is why it lives in `legacyPackages`: `packages` must hold derivations
only. Each wrapper keeps the harness's own binary name, so `t3code` can take
them as `providerPackages` — its wrapper prefixes those on `PATH`, ahead of
anything the caller sets, and a `claude-print3d` would never be found. Its
`T3CODE_HOME` is separate because a second server on a home already in use
exits with `ServerAlreadyRunningError`.

`print3d`'s `preLaunch` opens OrcaSlicer and exports `AI_SLICER_STARTED`, so
the harnesses T3 Code spawns for each session do not reopen it after you
close it.

### Where the flake's outputs are defined

`flake.nix` holds only the inputs; every output is a flake-parts module under
`parts/`. Harnesses and profiles are perSystem options (`harnesses`,
`profiles`, both `lazyAttrsOf raw`) rather than `let` bindings, because the
profile machinery reads the harness specs from another file, and an option
is the one way a part can see what another part defined. `parts/pkgs.nix`
puts `pkgs` (with the opencode overlay), `llm` and `mkHarness` into every
perSystem module's arguments. The split was checked output by output: every
package, profile, dev shell and formatter evaluated to the same drvPath
before and after. Only the statix check changed, because it reads the source
tree.

## How `ai-sync` decides what it owns

No manifest of past state: the target answers the question itself.

- absent → symlink it
- symlink into `/nix/store` → ours, retarget silently
- identical content → nothing to do
- a regular file that differs → diff and confirm

That keeps the prompts to the few files someone actually changed out of the
~70 a harness generates. `y`/`n`/`a`/`q`, and an `n` is remembered in
`.ai-sync-keep` so a file the harness rewrites itself — Claude Code's
`settings.json` is the standing example — is asked about once, not every launch.

Two things it must never do, both covered: block when there is no TTY (it keeps
what is there and prints one line), and consume the manifest it is reading —
hence `read -r reply </dev/tty`, since stdin is the manifest for the whole loop.
`AI_SYNC=force` or `=skip` bypasses the prompt entirely.

## Everything that is markdown lives under `content/`

It did not, at first — the opencode subflake's `agents/`, `skills/` and
`dcp.jsonc` came across at the flake root, and the ai module kept its own
`agents/`, `commands/` and `skills/` beside `default.nix`. Two directories
named `agents`, and both were written `../agents/…`: from `hmModules/*.nix`
that meant the opencode set, from `hmModules/ai/integrations/*.nix` it meant
the integration set. The same path string, two destinations, depending only on
which file you were reading.

They are now split by owner, and no module keeps content next to it:

- `content/skills`, `content/commands`, `content/agents`,
  `content/skill-patches`, `content/AGENTS.md` — the profile's payload, the
  portable half.
- `content/opencode/` — the `dcp.jsonc` both opencode modules share.
- `content/integrations/` — what `hmModules/ai/integrations/*` reference.

The integration paths are `../../../content/…`, which is deep but says exactly
where it lands.

## The harness packages shipped empty for a while

`nix run .#claude` gave you a bare claude: no skills, no commands, no MCP. It
exited 0, printed nothing unusual, and the wrapper was there. Two separate
faults, both silent.

**`mkHarness` filtered the wrong option.** It collected
`hmConfig.config.xdg.configFile`, but a module that writes an explicit
`"${config.xdg.configHome}/claude/…"` path does so through `home.file` and
never appears in `xdg.configFile` at all — the latter is an input that feeds
the former, not a view of it. Only opencode2, whose module happens to use
`xdg.configFile`, produced a non-empty manifest; claude, codex, copilot and
antigravity all shipped zero files. Nothing failed, because an empty manifest
is a valid manifest. It now filters `home.file` by `target`, and strips a
leading `/` first — upstream codex emits `/.config/codex/…`.

**Every target gate was `mkIf (hasXOption && …)`.** `mkIf false` is still a
definition of the path, so a harness package that did not import
`hmModules/opencode2.nix` — four of the five — failed to evaluate outright with
`The option 'programs.opencode2' does not exist`. Every other target's module
ships with home-manager, so only ours exposed it. The gates are
`optionalAttrs hasXOption (mkIf cfg.targets.<t> …)` now, `programs.mcp`
included; that block moved out of the always-on attrset to get the same
treatment.

The lesson for both: a harness package evaluates the module against a
throwaway user with *one* harness present, which is a much harsher environment
than any host here. Check `nix run` for each harness after touching the fan-out,
not just a host eval — a host has every module imported and hides all of this.

Two things stay as they are. The manifest destination is `$HOME/<relDir>`
rather than an `XDG_CONFIG_HOME`-derived path, because the evaluation resolves
`xdg.configHome` against the throwaway home anyway and `configDirVar` points
the harness at whatever we synced — for antigravity, `~/.gemini`, which is the
only path `agy` reads. And `nix run` on a non-opencode2 harness prints two
warnings about `programs.opencode2` being unavailable: that is the fan-out
correctly reporting a target with no module behind it, and it is worth more on
a host than it costs here.

## Where things live

```
builders/      mkHarness.nix + sync.sh — every package is built from these
hmModules/     home-manager modules; opencode/ holds v1, v2, oh-my and the service;
               pi/ is the fan-out half of pi.nix's module
nixosModules/  opencode-web
content/       every markdown payload
```

Three of those were somewhere else first, for no reason beyond how the opencode
subflake happened to be shaped when it was absorbed.

`mkHarness` sat in `packages/`, which reads as "the things exported as
packages" — and it is not one. It is a builder: it takes `pkgs`, calls
`homeManagerConfiguration` and `writeShellScriptBin`, and hands back a
derivation. That is what `flakes/packages/builders/` is for in this repo, and
what `build-support` is for in nixpkgs. It is not `lib/` material either —
everything in `flakes/lib` is a pure function that never sees `pkgs`. `sync.sh`
moved with it because `mkHarness` embeds it by relative path; they are one unit.

The three opencode modules were loose files at the top of `hmModules/`, mixed
in with `profile.nix` and the `ai`/`claude-code` directories, which made a
four-file harness look like three unrelated ones. They are `v1.nix`, `v2.nix`
and `service.nix` under `hmModules/opencode/` now; the exported attribute names
(`opencode`, `opencode2`, `opencode-service`) stay as they were, so nothing
downstream moved. v2 exists as a separate module because opencode 2.x renamed
the config keys, and its *option* names deliberately match v1 — so retiring v1
is deleting `v1.nix` and renaming the other.

`nixos.nix` was a single NixOS module at the flake root, next to `flake.nix`,
with nothing to say it was the opencode web server. It cannot live under
`hmModules/` — wrong class — so it is `nixosModules/opencode-web.nix`, named
after the attribute it exports and mirroring `hmModules/`.

`packages/` is gone. It held two hand-rolled ancestors of `mkHarness`, and
they are the subject of the next section.

## `nix run` was loud, and the noise was hiding a bug

The wall of `cmp: …: Is a directory` was not cosmetic. A multi-file skill is a
directory in the store, `cmp` cannot compare one, and its non-zero exit put all
38 of them down the "this file differs" path — so a non-interactive run
"kept your version" of skills that were never installed in the first place, and
an interactive one would have asked 38 questions it had no diff to show. The
comparison is `diff -rq` now, which handles a file and a tree alike, and the
prompt's diff adds `-r` when the source is a directory.

The report that followed listed all 38 paths on one line. It prints a count and
points at `AI_SYNC=force`; the names were never the useful part.

The two `trace: warning` lines above it came from the profile enabling all six
targets while the package carries one harness's module. `mkHarness` takes a
`target` now and turns the other five off — they had nothing to write anyway.
Watch the shadowing: `mkHarness` already had a local `target` helper for
`home.file` entries, and `t == target` against a *function* is quietly false
for every target, which strips a harness down to its `settings.json` without
failing. It is `targetOf` now.

`allTargets` is a literal list that has to track the module's `targets` option.
If it goes stale the missing target stays on and warns — the old noise, not a
breakage.

## The two opencode packages were `mkHarness` written out by hand

`packages/opencode.nix` and `oh-my-opencode.nix` predated `mkHarness` and were
near-identical copies of each other. They carried every fault it has since had
fixed, and one of its own:

- they filtered `xdg.configFile`, so they shipped **9 and 10 files** where the
  same module through `mkHarness` yields 70 and 71;
- they never imported `hmModules/ai` or `profile.nix`, so `nix run .#opencode`
  had no skills, no commands and no MCP servers — the one harness that did not;
- they `cp`'d under `if [ ! -f "$target" ]`, so a file installed once was never
  updated again, silently, no matter how far the flake moved on;
- and they printed `Installed <path>` per file.

Both are `mkHarness` calls now. `packages/` is gone with them.

oh-my-opencode is why `mkHarness` has `destDir`: it is the same opencode module,
which writes `opencode/`, pointed at `~/.config/oh-my-opencode` so it can run
beside a plain opencode without either touching the other's config. Every other
harness reads and writes one directory, so `destDir` defaults to `relDir`.

`nixosModules/opencode-web` can no longer `callPackage` a file for its default
and takes `aiInputs.self.packages.${system}.opencode` instead. This is fine —
the recursion warned about above is between the *option default* and the module
the package evaluates, and `self.packages` is not that edge.

## `nix run` on a machine that home-manager already manages

`ai-sync` retargets any symlink it finds pointing into `/nix/store`, on the
assumption that such a link is one of its own. On a host where home-manager
manages the same harness, it is not: home-manager's links point into a
`…-home-manager-files/…` path, and replacing one leaves a file home-manager did
not write. The next activation refuses to touch it and the whole
`home-manager-<user>.service` fails:

```
Existing file '/home/user/.config/claude/skills/claude-code-home-manager' would be clobbered
```

Twenty-five files, one `nix run`, and a broken rebuild.

Per-file skipping is not enough. A path home-manager does not manage *today*
but starts managing after a config change fails the same way, so the check is
whole-directory and happens before anything is written: if any file in the
manifest is already a `…-home-manager-files/…` symlink, `ai-sync` says so in one
line and exits. That is the right answer anyway — home-manager has the config
there already, and keeps it current.

Recovery, if it has already happened: delete the links under the harness's
config dir whose target is in the store but *not* under `-home-manager-files`,
drop `.ai-sync-keep`, and activate again.

### Checking the directory was not enough

The first version of that check read the config directory: if any file in the
manifest was already a `…-home-manager-files/…` symlink, stand down. It broke the
same machine a second time, and the reason is worth keeping.

Recovering from the first breakage means *deleting* the links `ai-sync` took
over, so home-manager can put its own back. That leaves those paths empty — and
an empty path is not a home-manager symlink, so the check saw a machine nobody
managed and reinstalled all 63 files. The check was blind in exactly the state
it existed to handle, because the evidence it read is the evidence a failed
activation destroys.

It now reads what home-manager *declares*:
`$XDG_STATE_HOME/home-manager/gcroots/current-home` → `home-files/<destDir>`.
That is the generation's own statement of what it owns, so it is true whether or
not the files are on disk, and it covers a path home-manager only starts
managing later. The directory scan stayed as a fallback for a home-manager that
keeps no such gcroot.

`destDir`, not `relDir`: oh-my-opencode writes the opencode module's output into
a directory of its own, and home-manager managing `.config/opencode` says nothing
about `.config/oh-my-opencode`.

One trap when testing this: `XDG_STATE_HOME` is absolute and independent of
`HOME`, so overriding only `HOME` points the check at your *real* generation and
a throwaway home stands down for the wrong reason. Override both.

## `opencode` means v2 now

v1 is retired to `opencode1`, with `op1` as a short alias. The swap is wider
than a rename because of one fact: **`programs.opencode` is home-manager's own
module**, not ours, and it hardcodes `xdg.configFile."opencode/…"` with no
config-dir option. v1 went through it, which is what owned `~/.config/opencode`
and put `opencode` in `home.packages`.

So v2 could only take that directory if v1 stopped using that module. v1 is now
a self-contained module of ours, modelled on v2's, writing `opencode1/` and
wrapping the binary itself. The cost is exact and was measured by diffing the
generated file lists: v1 loses two files, `tui.json` and `themes/stylix.json` —
home-manager's `tui`, `themes` and `tools` options are gone for v1, stylix
theming among them. `commands`, `agents` and `skills` are the module's own
options and still work. Nothing else changed.

The option names, which are the part that is easy to get wrong:

| what            | user-facing knob             | module namespace      |
|-----------------|------------------------------|-----------------------|
| opencode (v2)   | `modules.programs.opencode`  | `programs.opencode2`  |
| opencode 1      | `modules.programs.opencode1` | `programs.opencode1`  |

`programs.opencode` stays home-manager's and is simply unused — we cannot
declare it a second time, which is why v2's own namespace keeps the `2`.

### Neither version owns `opencode`; `modules.programs.opencode.default` picks

v2 briefly took the plain paths (`~/.config/opencode`, `~/.local/share/opencode`)
while v1 was isolated. That made switching the default a fight over who owns
them, so both are isolated now and the default is only a pointer:

| | v1 | v2 |
|---|---|---|
| launcher | `opencode1` (`op1`) | `opencode2` |
| config | `~/.config/opencode1` | `~/.config/opencode2` |
| data/state/cache | `~/.local/{share,state}/opencode1/opencode`, `~/.cache/opencode1/opencode` | same with `opencode2` |

Enabling either version enables the default one too (`mkDefault`), so a host
that turns on v1 alone still gets the v2 its `opencode` command points at. The
option's own default follows the imports: a harness package such as
`oh-my-opencode` evaluates the v1 module alone, and a fixed `"v2"` there failed
the "default is not enabled" assertion on every host that installs it.

The default version adds an `opencode` link to its launcher and an out-of-store
`~/.config/opencode → opencode<N>` symlink. That symlink is not what either
version reads — each launcher sets `OPENCODE_CONFIG_DIR` itself — it is for
tools that write into `~/.config/opencode` without going through a launcher.
Data needs no such symlink: only the launchers know where it is, and everything
that should reach it (`opencode-web` included) goes through one.

The data nesting is a cost, not an accident. opencode appends its own `opencode`
to each XDG root, so isolating data means exporting `XDG_DATA_HOME` and friends
from the launcher, and every child process opencode spawns inherits them.
`XDG_CONFIG_HOME` is deliberately left alone for that reason: moving it would
send gh, git and nu to an empty config dir.

v2's activation moves its old plain paths into the `opencode2` layout once
(`opencode2Migrate`, before `checkLinkTargets`, which would otherwise refuse to
replace the real `~/.config/opencode` with the symlink). It fails the
activation rather than move a database under a running TUI, but kills v2's
background `serve --service` daemons, which respawn on demand. A destination
that already exists is left alone with a warning, never merged.

`opencode-web` runs the default's launcher, so it gets that version's config and
data, and picks the subcommand to match: v2 renamed `web` to `serve`, with the
same `--hostname`/`--port` flags. Its NixOS `package` option is now only an
override.

The `nix run .#opencode` package writes `~/.config/opencode2` too, so on a host
that also runs this module it stands down instead of writing into whichever
version the `~/.config/opencode` symlink points at.

### Plugins do not come along

opencode v2 requires a plugin's default export to be `{id, effect}` or
`{id, setup}` and has no v1 compatibility path, so a v1 plugin fails to load
rather than degrading. Of the eleven v1 carries, none could be verified as
working on v2 — `opencode-pty` and `@tarquinen/opencode-dcp` publish v2
entrypoints but still declare `@opencode-ai/*` (the v1 scope) as their
dependencies, and both have open issues about installing under v2. v2 therefore
ships one plugin, `opencode-claude-auth-v2`, which does declare `@opencode/plugin`.

`dcp.jsonc` stays with v1 for the same reason. `oh-my-opencode` is v1-only, so
the `oh-my-opencode` package stays on v1 too.

## Skills must be store directories, never bare store files

opencode v2's background server (`opencode2 serve --service`) registered
**~1,020,000 inotify watches**, nearly all of this machine's 1,048,576 limit.
Every later `watch()` on the box failed, opencode's TUI included: it crashed on
`ENOSPC: no space left on device, watch '~/.local/state/opencode/latest/tui'`.
ENOSPC from `watch` is never about disk.

The watches were on `/nix/store`, recursively. v2 watches the directory holding
each *resolved* `SKILL.md`, and a single-file skill used to land as
`skills/<name>/SKILL.md → /nix/store/<hash>-hm_<name>.md`, whose parent is the
store itself. It also scans claude-code's skills directory, so claude-code's
single-file skills triggered it too. `builders/skillDir.nix` turns every file or
text skill into a one-file store directory (`writeTextDir "SKILL.md"`); the
opencode modules and the fan-out's claude-code target both route through it.
HM's claude-code links a derivation as a directory without IFD.

### A store-path *string* to a file slipped through

An integration that points into a package — openwiki's
`"${package}/…/integrations/openwiki/SKILL.md"` — is a string, not a Nix path,
so it matched neither the path branch nor the text branch: `isPathLike` passed
it through as if it were a directory. opencode then linked `skills/openwiki`
straight to the file, a skill with no `SKILL.md` inside it, and with the store
as its parent. Asking "file or directory?" of such a string means building the
package during evaluation (IFD), so `skillDir` decides by shape instead: a
single-line store path ending in `.md` is copied into a one-file directory by a
`runCommand`, which is resolved at build time. Skill directories never end in
`.md`, so nothing that was already a directory is caught.

The fix itself broke activation on every host that had the old generation.
`skills/openwiki` was a link to the file, and the new entry is `recursive`, so
home-manager tried `mkdir skills/openwiki` through that link and
`home-manager-<user>.service` failed with `File exists`. The orphan cleanup does not
remove it, because the path is still declared. `builders/staleSkillLinks.nix`
runs before `linkGeneration` in both opencode modules. It removes a skill
entry only when that entry is a link into a `-home-manager-files` store path
and does not resolve to a directory, so the same file→directory change on any
skill cannot wedge activation again.

Two wrong turns, both reverted: the server's cwd is not the cause
(`serve --service` does `process.chdir(home)` by design, so a unit's
`WorkingDirectory` is overridden anyway), and `watcher.ignore` does not help —
it filters reported events, not the tree that is walked.
(`opencode-web` briefly carried a `workingDirectory` option for this; removed.)

## opencode v2 needs `libwayland-client` on `LD_LIBRARY_PATH`

v2's TUI reads the clipboard natively: OpenTUI's `libopentui.so` speaks
`ext-data-control-v1` and `dlopen`s `libwayland-client.so.0`, falling back to
`libxcb.so.1`. The upstream `llm-agents` package wraps only `PATH`, so under
Nix both lookups miss and `ctrl+v` with an image on the clipboard does nothing,
with no error at all. `strace -e openat` during the keypress shows both
`ENOENT`s. The `opencode2` launcher prepends both libraries.
v1 is unaffected because it shells out to `wl-paste` instead.

## Agents are translated per harness

The agents used to be opencode's alone, set by both opencode modules. They now
go through `modules.programs.ai.agents` like commands, so every harness that
takes agents gets them. The files stay in opencode's frontmatter, and opencode
receives them verbatim. The other two cannot read that format:

- Claude Code skips an agent file with no `name` and reports nothing. The
  coderabbit agent had been forwarded verbatim for months and never loaded.
  opencode's `tools: {write: false}` map and `permission.edit: deny` mean
  nothing to it either; it wants `disallowedTools: Write, Edit`.
- Copilot CLI reads `tools` as an allowlist of aliases (`read`, `edit`,
  `execute`, …). A restricted agent therefore lists everything except what is
  denied. That also drops MCP tools from it, because an allowlist cannot say
  "all MCP servers", which is the price of keeping the read-only agents
  read-only there.

`builders/agentFor.nix` does both rewrites with yq at build time, so nothing
is read at evaluation. `mode`, `temperature` and `model` are dropped for both:
neither harness has a primary mode, and opencode model IDs are not theirs.

The opencode-only `browser-automation` skill went at the same time. It
described an opencode browser plugin's tools, and browser work now goes through
the global browser skills.

## Harness packages default to `llm-agents`

`modules.programs.ai` sets `mkDefault` packages for claude-code, codex,
copilot and antigravity from `llm-agents`. Without that, home-manager's
defaults would ship the nixpkgs builds, which lag far behind: codex was 0.156
in nixpkgs against 0.163 in `llm-agents`. These are the same packages
`mkHarness` already wraps for `nix run`, so a host and a `nix run` now agree
without the consumer naming them. opencode v1 and pi are left out because each
comes from its own flake (`opencode`, `pi.nix`), and opencode v2's module
already defaults to `llm-agents`.

## pi is pi.nix's module plus files of our own

pi comes from `lukasl-dev/pi.nix`, not `llm-agents`: its home-manager module
brings the package (cached on pi.cachix.org, hence no nixpkgs follows), the
bubblewrap jail, and a launcher that merges `settings` and `mcp` into the
agent dir with jq on every start. pi rewrites both files from its own UI, so a
merge suits them better than a store link.

That module writes no files at all. Rules, skills and prompt templates become
`--append-system-prompt`, `--skill` and `--prompt-template` flags on its
launcher. Feeding the shared content through those would only reach a `pi`
started through that exact launcher, and leave `mkHarness` nothing to sync. So
`hmModules/pi` writes `AGENTS.md`, `skills/` and `prompts/` into the agent dir
as files, which pi discovers on its own, and hands only MCP to pi.nix.
`mkHarness` takes `package` as a function of the evaluated config for this:
the binary to exec is pi.nix's `finalPackage`, not the bare package.

Four things are less obvious:

- The agent dir is `~/.config/pi`, like the other harnesses, not pi's own
  `~/.pi/agent`. It reaches pi.nix as an environment *file* that its launcher
  sources, so `${XDG_CONFIG_HOME:-$HOME/.config}` expands at launch. The
  attribute form is escaped into a literal at eval time, which for
  `nix run .#pi` is the throwaway `/tmp/runner`. A consumer who sets
  `environment` replaces that file, which is why the module warns when
  `PI_CODING_AGENT_DIR` goes missing.
- pi.nix's module requires `osConfig`, which only home-manager's NixOS module
  passes. `hmModules/pi` defaults `_module.args.osConfig` to `{}`; a special
  arg wins over it.
- The two are paired where they are used (`piModule` in `parts/modules.nix`,
  the pi harness in `parts/harnesses/native.nix`), not by an `imports` inside
  `hmModules/pi`: that would read `aiInputs`, which for an exported module is a
  `_module.args` value, and `imports` cannot depend on those without infinite
  recursion.
- pi also loads `~/.agents/skills`, where the Orca and Superset apps install
  their skills at runtime. Every one there is a stale copy of a skill this
  flake ships (or an old name of one, like Orca's `computer-use`), and each
  printed a collision at startup, so `settings.skills` excludes the directory
  by absolute path. A pattern relative to the agent dir cannot reach it: pi
  matches each source against its own base dir.

MCP servers are reshaped into pi's `mcp.json` form: opencode's `oauth.enabled`
is dropped, because pi signs in whenever a server asks, and `env.<x>.file`
becomes pi's `!cat <path>` command value. pi's default exposure, `codemode`,
hides a server's tools behind scripts. The profile sets `direct` only while the
gateway is on, when pi sees one server with a handful of meta tools; for the
full server list it would declare every tool to the model.

## One LLM proxy, two shapes

`modules.programs.ai.proxy` (`hmModules/ai/proxy.nix`) is null here and set
per host, because the URL and key are the host's. The `ai` module owns it, not
each harness module, so one host setting reaches all of them.

Harnesses that hold several providers (opencode v1 and v2, pi) get the proxy
*beside* their own logins: one provider per API family, because CLIProxyAPI
serves Claude over Anthropic Messages, GPT over OpenAI Responses and Gemini
over its own API, and translating everything through chat-completions loses
prompt caching and thinking. None of them reads a custom provider's model list
from `/v1/models`, so pi and opencode v2 get a plugin of ours that does
(`content/proxy-models`): `discover.mjs` fetches CLIProxyAPI's codex-format
catalog (`/v1/models?client_version=1`, which adds context windows, modalities
and reasoning levels to the bare ids, but drops the `owned_by` that plain
`/v1/models` carries, so it fetches both), routes `claude*` ids and aliases whose
display name is a Claude model to Anthropic, `gemini*` to Gemini and the rest to
Responses, and lays `models` over the result. Responses models not owned by
OpenAI (the free Zen models as `opencode`, Meta's) get a provider per owner, so the picker
does not file them under OpenAI. Each catalog reasoning level becomes an opencode
variant shaped like opencode's own for that SDK; without variants the model
offers no reasoning at all. Both catalog endpoints list only
models whose account is available at that moment (76 then 44 within minutes), so
a model in `models` is the way to keep one listed through a cooldown. A
catalog that cannot be reached leaves just `models`. opencode v1 has a different
plugin API and keeps the static `models` list.

Pi Roam takes the same pi-format providers, but only from a file:
`~/.config/pi/server/<pi>/models.json`, read live, never from the
`~/.config/pi/` family folder pi uses. It has no extension hook for providers
and lists no catalog for a custom endpoint, so a file written once from
`models` would show only the pinned aliases. Instead `write.mjs` runs
`discover()` and replaces the file each time `pi-roam` starts a server, through
`modules.programs.pi.roam.preStart`, which the `pi` module wraps around the
package (the status and plugin subcommands skip it). Pi Roam treats the file
as its own configuration and never writes it, so hand edits there are lost on
the next start. Only the default Pi's file is written. The `app` launcher
(`webapp-pi-roam`) goes through the same wrapped `pi-roam`, so opening the
window refreshes the providers too.

The plugin is built per harness into a self-contained directory (code, shared
module and generated `config.json` side by side), because pi may resolve
imports through the unresolved `extensions/<name>-models` symlink, where `../`
is the agent dir. Neither plugin imports a package: opencode v2 takes plain
`{id, setup}` and `Provider.Info`/`Model.Info` objects, and pi a plain
factory.

Claude Code, Codex, Copilot CLI and Antigravity take one endpoint per process,
so each gets a `<bin>-<name>` launcher and the plain command keeps its login.
`default` makes the proxy their only endpoint, and has to reach callers that
never look at `PATH`: the Agent SDK and ACP adapters run their own bundled
Claude Code, the Codex IDE extension its own codex, and both read the user
config. So Claude gets `env.ANTHROPIC_BASE_URL` plus `apiKeyHelper` (which
outranks an OAuth login) in settings.json, and Codex `model_provider` in
config.toml. Copilot and agy have no such file, so their launchers take the
plain names at `hiPrio`, winning the `home.packages` collision with the
harness's own package; only a caller holding the store path escapes them.
Overriding `programs.<x>.package` itself would catch that too, but the
override needs the package it replaces, which is a recursion.
`<bin>-direct` launchers are the way back to each login. `claude-direct` drops
the user settings with `--setting-sources project,local` and loads a copy
without the proxy keys through `--settings`, because a higher layer can
override `env` but cannot remove `apiKeyHelper`.

How each one takes the key without the store:

- Claude: `ANTHROPIC_AUTH_TOKEN` read in the launcher. Settings-file `env`
  would land in the store, and outranks the shell anyway.
  Under `default`, `apiKeyHelper` cats the key link instead.
- Codex: the provider in config.toml with `auth.command = cat <file>`; the
  launcher only selects it with `-c model_provider=<name>`. `wire_api = "chat"`
  is gone from Codex, so Responses is the only choice.
- Copilot: `COPILOT_PROVIDER_*` in the launcher, the only interface it has. The
  model's `api` picks `anthropic` or `openai` with the Responses or
  completions wire format.
- Antigravity: `modelProvider = "gemini"` is read only from
  `~/.gemini/antigravity-cli/settings.json`, and agy has no config-dir
  variable, so setting it there would make plain `agy` demand a key too. The
  launcher runs agy under `~/.local/share/agy-<name>` as HOME: the real home's
  entries are linked in so git, gh and the rest still work, and `.gemini` is
  rebuilt from home-manager's files plus its own settings.json, which keeps
  its conversations apart. agy ignores `GEMINI_MODEL`, so the model goes in as
  `--model`. It sends the API name without the tier suffix (`--model
  gemini-3.8-flash-high` requests `gemini-3.8-flash`), which CLIProxyAPI only
  serves under an alias.

Every consumer reads the key through one symlink,
`$XDG_STATE_HOME/ai-proxy/<name>-api-key`, which activation points at
`apiKeyFile`. home-manager's agenix reports that path with a literal
`${XDG_RUNTIME_DIR}`, and only a shell expands it: Codex's `auth` command,
opencode's `{file:}`, pi's `!cat` and the models plugin all read it verbatim, and a quoted `cat`
in the launchers did too (`claude-proxy` failed on its first real run).
Activation expands it once, so the link holds the real `/run/user/<uid>` path.

Testing against a live proxy has two traps. opencode v2 hands `run` to its
background service, which keeps the config it started with, so a test config
needs `--standalone` (and a host needs the service restarted after a switch).
And `nix run .#pi` exports `PI_CODING_AGENT_DIR` itself, overriding one set
for the test.
