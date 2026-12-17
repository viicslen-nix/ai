<div align="center">

# ai

**One set of skills, commands, agents and MCP servers, fanned out to every AI coding harness.**

[![flake-parts](https://img.shields.io/badge/built_with-flake--parts-7EBAE4?style=flat-square&logo=nixos&logoColor=white)](https://flake.parts)
[![Home Manager](https://img.shields.io/badge/Home_Manager-modules-41439A?style=flat-square)](https://github.com/nix-community/home-manager)
[![Harnesses](https://img.shields.io/badge/harnesses-Claude_Code_·_opencode_·_Codex_·_Copilot_·_Antigravity_·_pi-555?style=flat-square)](#try-it)

</div>

Declare your context once as `modules.programs.ai`. Each harness receives it
in the shape it expects: Markdown commands for one, a TOML block for another,
a plugin directory for a third.

## Try it

```bash
nix run github:viicslen-nix/ai#claude   # or #opencode #codex #copilot #antigravity #pi #grok #muse
```

Each package is the real harness plus its config. The wrapper symlinks the
config files into the harness's directory, then runs it. A file you edited
by hand gets a diff and a prompt before it is replaced (`AI_SYNC=force` /
`skip` to decide up front). Where home-manager already manages the harness,
the wrapper leaves the files to home-manager.

**Profiles** add config on top, in a separate directory (`~/.config/claude-print3d`):

```bash
nix run github:viicslen-nix/ai#profile.print3d          # T3 Code with every harness
nix run github:viicslen-nix/ai#profile.print3d.claude   # one harness
```

## What's in it

| | |
| --- | --- |
| **Skills** | 20 from [mattpocock/skills](https://github.com/mattpocock/skills), plus local and vendored ones in `content/skills` |
| **Commands** | `ask`, `improve`, `investigate`, `understand`, `verify-findings` |
| **Agents** | `ask`, `debug`, `documentation`, `pr-review-fixer`, `review`, `security` |
| **Context** | [`content/AGENTS.md`](content/AGENTS.md), the global prompt |
| **MCP servers** | context7, gh_grep, linear, playwright — OAuth or no auth |
| **Integrations** | On: gateway, mempalace, coderabbit, open-code-review, openwiki, ponytail. Opt-in: orca, superset, browser-harness, agent-desktop, jev |

## Use it as a flake input

```nix
{
  inputs.ai.url = "github:viicslen-nix/ai";
  # home-manager:
  imports = [inputs.ai.homeManagerModules.default];
}
```

`default` brings everything above. Import `ai` alone for the mechanism
without the opinions, or a single harness module. Set
`inputs.ai.inputs.omniflake.follows` to share your home-manager pin.

<details>
<summary><b>All outputs</b></summary>

| Output | What |
| --- | --- |
| `packages.<system>.<harness>` | `claude`, `codex`, `copilot`, `antigravity`, `pi`, `grok`, `muse`, `opencode` (v2, default), `opencode1`, `oh-my-opencode` |
| `legacyPackages.<system>.profile.print3d[.<harness>]` | The print3d profile |
| `homeManagerModules.default` | Everything, `aiProfile` on |
| `homeManagerModules.ai` / `.profile` | The fan-out / the opinions |
| `homeManagerModules.claude-code` / `.opencode` / `.opencode1` / `.pi` / `.t3code` | One harness each |
| `homeManagerModules.opencode-service` / `nixosModules.opencode-web` | opencode as a web service, per user / for every user |
| `devShells`, `formatter`, `checks` | Recipe tools, treefmt, statix |

Systems: `x86_64-linux`, `aarch64-linux`, `x86_64-darwin`, `aarch64-darwin`.

</details>

## Options

```nix
modules.programs.ai = {
  context = ./AGENTS.md;
  skills.my-skill = ./skill.md;              # a file, a directory, or text
  commands.deploy = ./deploy.md;
  agents.reviewer = ./reviewer.md;
  mcps.context7.url = "https://mcp.context7.com/mcp";

  targets.codex = false;                     # every harness is on by default
  skillRenames.code-review = "review-code";  # point callers at your fork
  integrations.mempalace.enable = true;
};
```

Each target writes only what its harness accepts:

| Target | context | agents | commands | skills | MCP |
| --- | :-: | :-: | :-: | :-: | :-: |
| `claude-code`, `opencode`, `opencode1` | ✓ | ✓ | ✓ | ✓ | ✓ |
| `github-copilot-cli` | ✓ | ✓ | — | ✓ | ✓ |
| `antigravity-cli`, `pi` | ✓ | — | ✓ | ✓ | ✓ |
| `codex` | ✓ | — | — | ✓ | ✓ |

<details>
<summary><b>opencode v1 and v2</b></summary>

Both install side by side. `modules.programs.opencode.default` (`"v2"` /
`"v1"`) picks which one gets the `opencode` command.

| | v1 | v2 |
| --- | --- | --- |
| launcher | `opencode1` (`op1`) | `opencode2` |
| config | `~/.config/opencode1` | `~/.config/opencode2` |

v1 plugins do not load on v2, and v1 has no stylix theming.

</details>

<details>
<summary><b>An LLM proxy for every harness</b></summary>

```nix
modules.programs.ai.proxy = {
  baseUrl = "https://cliproxy.example.ts.net";   # root, no /v1
  apiKeyFile = config.age.secrets.cliproxyapi-api-key.path;
  models.claude-opus-5-5 = { api = "anthropic"; reasoning = true; };
};
```

opencode and pi get a provider per API. Claude, Codex, Copilot and agy get a
second command (`claude-proxy`, …). With `default = true` the proxy takes the
plain name instead and `<bin>-direct` keeps the harness's own login.

</details>

## Credentials

None live here: every bundled MCP server uses OAuth or no auth. For one that
needs a token, have mcp-gateway expand it from the environment, so it never
lands in the world-readable store:

```nix
modules.programs.ai.mcps.my_service = {
  url = "https://example.com/mcp";
  headers."X-Api-Key" = "\${MY_SERVICE_KEY}";
};
systemd.user.services.mcp-gateway.Service.EnvironmentFile = "%t/agenix/my-service";
```

## Working on it

```bash
nix develop       # gh, git, just, alejandra
nix fmt           # deadnix, statix, alejandra, shfmt
nix flake check
just --list       # vendor-skills, update-skills, skills, skill-changes, …
```

[`AGENTS.md`](AGENTS.md) holds the rules for changing this repo, and
[`docs/context/`](docs/context/README.md) explains why things are built the way they are.
