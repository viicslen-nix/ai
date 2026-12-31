{
  lib,
  config,
  options,
  aiInputs,
  ...
}:
with lib; let
  cfg = config.modules.programs.aiProfile;

  inherit
    (aiInputs.viicslen-lib.lib.skills)
    mkMarkdownAttrSet
    mkSkillAttrSet
    selectFromInput
    patchSkill
    ;

  tstack = aiInputs.tstack-skills;
  mattpocock = aiInputs.mattpocock-skills;

  # Curated by name — the upstream repo also carries in-progress/misc/deprecated.
  upstreamSkills =
    selectFromInput mattpocock [
      "skills/engineering/codebase-design"
      "skills/engineering/diagnosing-bugs"
      "skills/engineering/domain-modeling"
      "skills/engineering/grill-with-docs"
      "skills/engineering/implement"
      "skills/engineering/implement-spec"
      "skills/engineering/improve-codebase-architecture"
      "skills/engineering/prototype"
      "skills/engineering/research"
      "skills/engineering/retro"
      "skills/engineering/tdd"
      "skills/engineering/to-spec"
      "skills/engineering/to-tickets"
      "skills/engineering/triage"
      "skills/engineering/wayfinder"
      "skills/productivity/grill-me"
      "skills/productivity/grilling"
      "skills/productivity/handoff"
      "skills/productivity/to-questionnaire"
      "skills/productivity/wait-what"
      "skills/productivity/writing-for-agents"
    ]
    // selectFromInput tstack [
      "skills/council"
      "skills/full-stop"
      "skills/modernize"
      "skills/takeover"
    ];

  localSkills = mkSkillAttrSet ../content/skills;
  # `gh skill` records each vendored skill's origin in its frontmatter.
  fromRepo = repo:
    attrNames (filterAttrs (_: path:
      hasInfix "github-repo: https://github.com/${repo}\n"
      (builtins.readFile (
        if pathIsDirectory path
        then path + "/SKILL.md"
        else path
      )))
    localSkills);

  patchedSkills = {
    grilling =
      patchSkill
      "${mattpocock}/skills/productivity/grilling/SKILL.md"
      (import ../content/skill-patches/grilling.nix);
    implement =
      patchSkill
      "${mattpocock}/skills/engineering/implement/SKILL.md"
      (import ../content/skill-patches/implement.nix);
    wayfinder =
      patchSkill
      "${mattpocock}/skills/engineering/wayfinder/SKILL.md"
      (import ../content/skill-patches/wayfinder.nix);
    full-send =
      patchSkill
      "${tstack}/skills/full-send/SKILL.md"
      (import ../content/skill-patches/full-send.nix);
    full-stop =
      patchSkill
      "${tstack}/skills/full-stop/SKILL.md"
      (import ../content/skill-patches/full-stop.nix);
    catch-up =
      patchSkill
      "${tstack}/skills/catch-up/SKILL.md"
      (import ../content/skill-patches/catch-up.nix);
    council =
      patchSkill
      "${tstack}/skills/council/SKILL.md"
      (import ../content/skill-patches/council.nix);
    leaving-pr-comments =
      patchSkill
      "${tstack}/skills/leaving-pr-comments/SKILL.md"
      (import ../content/skill-patches/leaving-pr-comments.nix);
  };
in {
  options.modules.programs.aiProfile = {
    enable = mkEnableOption (mdDoc "the opinionated AI harness profile — skills, commands, plugins and the credential-free MCP backends") // {default = true;};
    playwright.enable = mkEnableOption (mdDoc "the Playwright MCP backend, which launches its own Chromium per session");
    remoteMcps.enable =
      mkEnableOption (mdDoc "the remote context7, gh_grep and linear backends; turn off when a shared gateway serves them")
      // {default = true;};
  };

  config = mkIf cfg.enable (mkMerge [
    # `mkIf` is not enough — the module system rejects the *path* before it
    # reads the condition, so a harness package that imports only the ai module
    # would fail on `modules.programs.claude-code` not existing.
    (optionalAttrs (options.modules.programs ? claude-code) {
      modules.programs.claude-code = {
        marketplaces = {
          hellosverre-mods = "hellosverre/claude-skins";
          mempalace = "MemPalace/mempalace";
          worktrunk = "max-sixty/worktrunk";
        };

        plugins = {
          "cc-plugin-you-should-know@builtin" = true;
          "document-skills@anthropic-agent-skills" = true;
          "example-skills@anthropic-agent-skills" = false;
          "laravel-simplifier@laravel" = true;
          "skins@hellosverre-mods" = true;
          "mempalace@mempalace" = true;
          "phpstorm-plugin@phpstorm-marketplace" = true;
          "worktrunk@worktrunk" = true;
          "playground@claude-plugins-official" = true;
        };
      };
    })

    # With the gateway on, pi sees one server of a few meta tools, which is not
    # worth pi's default of reaching them only through codemode scripts.
    (optionalAttrs (options.modules.programs ? pi) {
      modules.programs.pi.mcpExposure = mkIf config.modules.programs.ai.integrations.gateway.enable (mkDefault "direct");
    })

    {
      modules.programs.ai = {
        enable = true;
        integrations = {
          gateway = {
            enable = true;
            # Must stay fixed: Clerk only accepts the redirect port the client was registered with.
            settings.backends = mkIf cfg.remoteMcps.enable {
              context7.oauth.callback_port = 33418;
              linear.oauth.callback_port = 33419;
            };
          };
          mempalace.enable = true;
          coderabbit.enable = true;
          open-code-review.enable = true;
          openwiki.enable = true;
          ponytail.enable = true;
        };
        context = ../content/AGENTS.md;
        # Order matters — last wins, and ./skills shadows both upstream layers.
        skills = upstreamSkills // patchedSkills // localSkills;
        skillRenames = {
          code-review = "review-code";
          full-send = "ship-it";
          # "Full stop" means halt at once, never this PR workflow.
          full-stop = "merge-ready";
        };
        # Only collections that drive a tool get a namespace.
        skillNamespaces.stitch = fromRepo "google-labs-code/stitch-skills";
        # Rarely used, and the gateway serves the Stitch tools on demand.
        manualNamespaces = ["stitch"];
        commands = mkMarkdownAttrSet ../content/commands;
        agents = mkMarkdownAttrSet ../content/agents;

        # Credential-free backends only. Anything needing a secret is the
        # consumer's to add, so this flake stays runnable anywhere.
        mcps =
          optionalAttrs cfg.remoteMcps.enable {
            context7 = {
              url = "https://mcp.context7.com/mcp";
              oauth.enabled = true;
            };
            gh_grep = {
              url = "https://mcp.grep.app";
              protocol_version = "2025-06-18";
            };
            linear = {
              url = "https://mcp.linear.app/mcp";
              oauth.enabled = true;
            };
          }
          // optionalAttrs cfg.playwright.enable {
            playwright = {
              command = "npx";
              args = [
                "-y"
                "@playwright/mcp@latest"
                "--ignore-https-errors"
                "--browser"
                "chromium"
              ];
            };
          };
      };
    }
  ]);
}
