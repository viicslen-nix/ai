# Harnesses whose module ships with home-manager, or with this flake.
{inputs, ...}: {
  perSystem = {llm, ...}: {
    harnesses = {
      claude = {
        modules = [../../hmModules/claude-code];
        enable = {
          programs.claude-code.enable = true;
          modules.programs.aiProfile.enable = true;
        };
        target = "claude-code";
        package = llm.claude-code;
        configDirVar = "CLAUDE_CONFIG_DIR";
      };

      codex = {
        enable = {
          programs.codex.enable = true;
          modules.programs.aiProfile.enable = true;
        };
        target = "codex";
        package = llm.codex;
        configDirVar = "CODEX_HOME";
      };

      pi = {
        modules = [inputs.pi.homeModules.default ../../hmModules/pi];
        enable = {
          programs.pi.coding-agent.enable = true;
          modules.programs.aiProfile.enable = true;
        };
        target = "pi";
        # pi.nix's launcher, which merges settings.json and mcp.json in first.
        package = hm: hm.programs.pi.coding-agent.finalPackage;
        configDirVar = "PI_CODING_AGENT_DIR";
      };

      copilot = {
        enable = {
          programs.github-copilot-cli.enable = true;
          modules.programs.aiProfile.enable = true;
        };
        target = "github-copilot-cli";
        package = llm.copilot-cli;
        mainProgram = "copilot";
        configDirVar = "COPILOT_HOME";
      };

      # No config-dir variable exists: `agy` reads ~/.gemini wherever it
      # runs, so that is what gets synced — this one harness is not
      # self-contained on a borrowed machine.
      antigravity = {
        enable = {
          programs.antigravity-cli.enable = true;
          modules.programs.aiProfile.enable = true;
        };
        target = "antigravity-cli";
        package = llm.antigravity-cli;
        mainProgram = "agy";
        configDirVar = null;
        relDir = ".gemini";
      };
    };
  };
}
