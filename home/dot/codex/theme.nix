# ---
# Module: Codex Desktop Theme
# Description: Sync both native window palettes with DMS
# Scope: Home Manager
# ---

{
  config,
  lib,
  pkgs,
  ...
}:
let
  python = pkgs.python3.withPackages (ps: [ ps.tomlkit ]);
  palette = mode: {
    accent = "{{colors.primary.${mode}.hex}}";
    accentSource = "custom";
    ink = "{{colors.on_surface.${mode}.hex}}";
    surface =
      if mode == "dark" then
        "{{colors.surface_container.dark.hex}}"
      else
        "{{colors.surface_container_low.light.hex}}";
    opaqueWindows = true;
    contrast = if mode == "dark" then 60 else 45;
    semanticColors = {
      diffAdded = if mode == "dark" then "#75d69e" else "#146b3c";
      diffRemoved = "{{colors.error.${mode}.hex}}";
      skill = "{{colors.tertiary.${mode}.hex}}";
    };
  };
  template = pkgs.writeText "codex-palettes.json.template" (
    builtins.toJSON {
      appearanceDarkChromeTheme = palette "dark";
      appearanceLightChromeTheme = palette "light";
    }
  );
  sync = pkgs.writeShellScript "codex-theme-sync" ''
    exec ${python}/bin/python3 ${./sync-theme.py}
  '';
in
{
  xdg.configFile."matugen/config.toml".text = lib.mkAfter ''
    [templates.warden_codex]
    input_path = "${template}"
    output_path = "${config.home.homeDirectory}/.cache/dms/codex-palettes.json"
    post_hook = "${sync}"
  '';
}
