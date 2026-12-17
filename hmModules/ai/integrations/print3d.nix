{
  lib,
  cfg,
  pkgs,
  aiInputs,
  isAttrs,
}:
with lib; let
  p3d = cfg.integrations.print3d;
  uv = getExe pkgs.uv;
  orcaslicer-mcp = aiInputs.packages.packages.${pkgs.stdenv.hostPlatform.system}.python.orcaslicer-mcp;

  # Keep in step with the version the MCP launch pins below.
  build123dMcpVersion = "0.3.92";
  build123dMcpWheel = pkgs.fetchzip {
    url = "https://files.pythonhosted.org/packages/py3/b/build123d-mcp/build123d_mcp-${build123dMcpVersion}-py3-none-any.whl";
    extension = "zip";
    stripRoot = false;
    hash = "sha256-nmvTMZ0ESe0myVeQnSmQEMH+khHdqFV4cvGF7LppERE=";
  };
  upstreamSkill = name: "${build123dMcpWheel}/build123d_mcp/skills/${name}/SKILL.md";

  # Loupe needs mcp<2 (nixpkgs has 2.x) and breaks under `uvx`, which unpacks its bundled scripts inside uv's cache.
  loupeSrc = pkgs.fetchzip {
    url = "https://files.pythonhosted.org/packages/py3/l/loupe-cad/loupe_cad-1.0.2-py3-none-any.whl";
    extension = "zip";
    stripRoot = false;
    hash = "sha256-YM0T4RZ18r+PaCbWdw8vP7bkNpoIxo6igE8g4GR8LDA=";
  };
in {
  # Upstream's own skills, read from the wheel the server runs; its install_skill tool would write them into each project.
  skills =
    aiInputs.viicslen-lib.lib.skills.mkSkillAttrSet ../../../content/integrations/skills/print3d
    // genAttrs ["b123d-modeling" "b123d-edit" "b123d-repair"] upstreamSkill
    // optionalAttrs p3d.slicer.enable {orcaslicer-mcp = orcaslicer-mcp.skill;};

  mcps =
    optionalAttrs p3d.functional.enable {
      build123d = {
        command = uv;
        args = ["tool" "run" "--python" "3.12" "build123d-mcp@${build123dMcpVersion}"];
      };
      loupe = {
        command = uv;
        args = ["run" "--no-project" "--python" "3.12" "--with" "mcp>=1.2,<2" "python" "-c" "from loupe_cad.loupe_mcp import main; main()"];
        # Each Loupe tool shells out to `uv run <script>.py`.
        env = {
          PYTHONPATH = "${loupeSrc}";
          PATH = "${pkgs.uv}/bin";
        };
      };
    }
    // optionalAttrs p3d.slicer.enable {
      orcaslicer.command = getExe orcaslicer-mcp;
    }
    // optionalAttrs p3d.organic.enable {
      comfyui = {
        command = uv;
        args = ["tool" "run" "--python" "3.12" "--from" "comfy-mcp==0.13.0" "--with" "comfy-cli==1.32.0" "comfy-mcp"];
        env.COMFYUI_URL = p3d.organic.comfyUrl;
      };
    };

  options = {
    print3d = {
      enable = mkEnableOption (mdDoc "MCP servers for designing 3D-printable models");

      functional.enable = mkEnableOption (mdDoc "build123d CAD and Loupe review MCP servers for functional parts") // {default = true;};

      slicer.enable = mkEnableOption (mdDoc "the OrcaSlicer MCP server, which drives a running OrcaSlicer 2.5 with its MCP plugin") // {default = true;};

      organic = {
        enable = mkEnableOption (mdDoc "the ComfyUI MCP server for organic models (Hunyuan3D)");

        comfyUrl = mkOption {
          type = types.str;
          default = "http://127.0.0.1:8188";
          description = mdDoc "ComfyUI instance the MCP server drives; nothing here starts one.";
        };
      };
    };
  };

  warnings =
    optional (p3d.enable && !(isAttrs cfg.skills))
    "`modules.programs.ai.integrations.print3d.enable` adds its skills only when `modules.programs.ai.skills` is an attribute set.";
}
