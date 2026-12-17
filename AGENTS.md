# AGENTS.md

Rules for agents changing this repo. `content/AGENTS.md` is a different file:
it is the global prompt this flake ships to every harness, so repo rules never
go there. The story behind each rule lives in `docs/context/`, which mirrors the repo:
`<dir>` maps to `docs/context/<dir>.md`, or `docs/context/<dir>/README.md`
when a subdirectory has its own; the root's is `docs/context/README.md`. Read
the root's and the one for the directory you touch before changing the code a
rule guards.

## Skills

A skill reaches `modules.programs.ai.skills` through one of three layers, last
wins (`hmModules/profile.nix`): upstream verbatim, upstream patched, local.

- **Upstream edit** → a `patchSkill` file in `content/skill-patches/<name>.nix`,
  anchored on plain ASCII spans. It returns a string, so use it only on
  single-file skills. A local copy in `content/skills` is the last resort: it
  stops tracking upstream.
- **A skill shipped inside a built package** (browser-harness) cannot take
  `patchSkill`, which would read the package at eval time (IFD). Edit it in a
  `runCommand` over the store path, as `integrations/browser-harness.nix` does.
- **"Call our skill instead of theirs"** (a local fork under another name) →
  `skillRenames.<old> = "<new>"`, never one patch per caller. `review-code`
  for upstream `code-review` is the worked example.
- **Upstream bump** (`mattpocock-skills`) → diff the curated list in
  `profile.nix` against `find skills -name SKILL.md` in the new rev. A removed
  skill fails the eval inside `selectFromInput` with a trace that never names it.
- **Rewriting skill bodies** goes through `builders/renameSkills.nix`. Keep a
  multi-file skill a directory (copy it, replace `SKILL.md`), read only real
  paths and text, and pass store-path strings through untouched: reading one
  is IFD.
- **Every file or text skill** a harness receives is a one-file store directory
  (`builders/skillDir.nix`). A bare store file makes opencode watch all of
  `/nix/store`.

## Namespaces

A namespace follows Claude Code plugins: Claude gets `/<ns>:<short>` from a
plugin, every other harness gets flat `<ns>-<short>`; `short` drops an upstream
`<ns>-` prefix.

- **Integrations** with more than one skill are namespaced by default
  (`integrations.<name>.skillNamespace`); single-skill ones stay flat.
- **Vendored collections** get `skillNamespaces.<ns>` only when they drive a
  tool or integration (stitch: yes; effective-html, plan-it, mattpocock: no).
  Select members by their recorded `github-repo` (`fromRepo` in `profile.nix`),
  not a hand-kept list.
- **Claude plugins load through `CLAUDE_CODE_PLUGIN_DIRS`** in `settings.json`
  `env`, from the store. Keep them out of `skills/`: opencode scans
  `~/.claude/skills` recursively and lists every short name as its own skill.
  Add a directory to `modules.programs.claude-code.pluginDirs`, never to the
  variable itself: a second definition of it is a conflict.
- **Claude Code mods** live in `content/claude-mods/<name>/`; each directory
  gets `modules.programs.claude-code.mods.<name>.enable` (off by default). Run
  `claude plugin validate` and `claude plugin test` in it, and try it live with
  `claude --plugin-dir <dir>`, which hot-reloads and writes the gitignored
  `.claude-plugin/types/` and `tsconfig.json` for `tsc`.
- **References** rewrite per view: `ns:x`, the flat name, `../old/` links, and
  a bare old name only when it is hyphenated. Generic names (`setup`, `page`)
  are prose elsewhere.

## Integrations

An integration is a file in `hmModules/ai/integrations/` returning any of
`skills`, `commands`, `agents`, `mcps`, `hooks`, `options`, `config`, `warnings`.
Its options live at `modules.programs.ai.integrations.<name>`, read as
`cfg.integrations.<name>`; the old `modules.programs.ai.<name>` path is a
renamed alias that warns.

- **It installs its own CLI**: a `package` option (default from `aiInputs`, or
  nixpkgs when it is packaged there, like mcp-gateway)
  and `home.packages = [package]` under `enable && installPackage`.
  `installPackage` is generated for every integration that declares `package`;
  it only gates `PATH`, so MCP commands, services and wrappers keep using the
  package by store path. Consumers never install it separately.
- **Every integration is opt-in**, GUI apps (`orca`) included: the consumer's
  preset or host enables it. A GUI *piece* of an enabled integration
  (browser-harness's profile launcher) defaults to
  `osConfig.services.graphical-desktop.enable`. `default.nix` reads `osConfig`
  as `args.osConfig or {}` and passes it on: standalone `nix run` evals have none.
- **Wire a new one** into `hmModules/ai/default.nix`: the `import`, and each of
  `skillIntegrations` (if it has skills, else `allIntegrations`), the `config`
  list, and the `warnings` list that applies.
- **Vendor its skills** into `content/integrations/skills/<name>` with
  `just vendor-integration-skills <name> <owner/repo> …`, pinned to the release
  that matches its package (Superset: `--pin cli-v<version>`), and warn when the
  pin and the package drift apart, as `integrations/superset.nix` does. Take
  skills from a built package only by a known file path; listing its directory
  is IFD.
- **Credentials** stay with the consumer; this flake ships only backends that
  authenticate with OAuth or not at all.
- **A harness with its own plugin** for the integration is listed in
  `nativeTargets`: it gets the plugin from the integration's `config` and skips
  the integration's skills and `context`. The other targets get the skills, and
  `context` is appended to theirs (`ponytail.nix` is the example).

## Agents

`content/agents/*.md` and integration agents are written in **opencode's
frontmatter**; `builders/agentFor.nix` translates them for Claude Code (adds
`name`, turns denied tools into `disallowedTools`) and Copilot CLI (a `tools`
allowlist). Map any new opencode tool or permission key in its `claudeTools` /
`copilotTools` tables, or the restriction is silently lost there.

## Flake layout

`flake.nix` is inputs only; outputs are flake-parts modules in `parts/`,
listed explicitly in its `imports`.

- **A harness** (`nix run .#<name>`) is an entry in the perSystem `harnesses`
  option, in the `parts/harnesses/` file for its kind (`native`, `opencode`,
  `via-codex` for a CLI with no home-manager module). `packages` is generated
  from it.
- **A profile** (`nix run .#profile.<name>`) is a file in `parts/profiles/`
  setting `profiles.<name> = { module; preLaunch; }`, imported from that
  directory's `default.nix`.
- **Exported modules** go in `parts/modules.nix` through `mkHmModule`, which
  supplies `aiInputs` and the dedup `key`.
- Paths inside `parts/` are relative to it (`../hmModules`, `../../builders`).

## Verifying

Evaluate the narrow option, never a whole system:

- skill names per view: `programs.opencode2.skills` (flat),
  `programs.claude-code.skills` (plain) and
  `programs.claude-code.settings.env.CLAUDE_CODE_PLUGIN_DIRS` (plugins);
- build the derivations you changed and read the rewritten `SKILL.md`s;
- for plugins, `claude --settings <file with that env> plugin list --json`
  shows each as `<ns>@inline`;
- after touching the fan-out, `nix run .#<harness>` for each harness: a host
  imports every module and hides what a single-harness package exposes.

`nix fmt` runs deadnix, statix, alejandra and shfmt (`treefmt.nix`); vendored
skills under `content/skills` and `content/integrations/skills` are excluded and
never reformatted. `nix flake check` adds `checks.statix`, which fails on what
`statix fix` skips, mainly repeated keys.

New files are invisible to the flake until `git add`ed.
