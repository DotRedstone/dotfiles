# ---
# Module: DMS Color Scheme Bridge
# Description: Propagates DMS light/dark mode to Antigravity and VS Code-family editors
# Scope: Home Manager
# ---
# Notes:
# - Appends to matugen/config.toml with mkAfter; DMS only reads [templates.*] before [config].
# - Editor themes are copied only into existing noctalia.noctaliatheme-* extension directories.

{ pkgs, lib, config, wardenDmsTemplates, ... }:
let
  homeDir = config.home.homeDirectory;
  jq = "${pkgs.jq}/bin/jq";
  # 保留上游语法和终端色，只调整界面层级和选中状态。
  editorTemplate = mode:
    let
      color = role: "{{colors.${role}.${mode}.hex}}";
      canvas = color (if mode == "dark" then "surface_container" else "surface_container_low");
      panel = color (if mode == "dark" then "surface_container_high" else "surface_container");
      overrides = pkgs.writeText "warden-editor-${mode}.json" (builtins.toJSON {
        "editor.background" = canvas;
        "sideBar.background" = panel;
        "activityBar.background" = panel;
        "titleBar.activeBackground" = panel;
        "statusBar.background" = panel;
        "editorGroupHeader.tabsBackground" = panel;
        "tab.inactiveBackground" = panel;
        "tab.inactiveForeground" = color "on_surface_variant";
        "tab.activeBackground" = color "secondary_container";
        "tab.activeForeground" = color "on_secondary_container";
        "tab.activeBorderTop" = color "secondary_container";
        "input.background" = color "surface_container_highest";
        "input.foreground" = color "on_surface";
        "quickInput.background" = color "surface_container_high";
        "list.activeSelectionBackground" = color "secondary_container";
        "list.activeSelectionForeground" = color "on_secondary_container";
        "list.focusBackground" = color "secondary_container";
        "list.focusForeground" = color "on_secondary_container";
        "list.hoverBackground" = color "surface_container_highest";
        "list.hoverForeground" = color "on_surface";
        "button.background" = color "primary";
        "button.foreground" = color "on_primary";
        "focusBorder" = color "primary";
        "sideBar.border" = "#00000000";
        "tab.border" = "#00000000";
        "titleBar.border" = "#00000000";
      });
    in
    pkgs.runCommand "warden-editor-${mode}.json.template" { } ''
      set -o pipefail
      # 仅忽略独立注释行，上游结构变化时让构建直接报错。
      sed -E '/^[[:space:]]*\/\//d' ${wardenDmsTemplates}/vscode-color-theme-${mode}.json \
        | ${jq} -e --slurpfile overrides ${overrides} '
          select(.colors | type == "object")
          | .name = "NoctaliaTheme"
          | .type = "${mode}"
          | .colors += $overrides[0]
        ' > "$out"
    '';

  antigravityTemplate = pkgs.writeText "antigravity-theme.json.template" ''
    {
      "userSettings": {
        "customThemeSeedsDark": {
          "background": "{{colors.surface_container.dark.hex}}",
          "foregroundOverride": "{{colors.on_surface.dark.hex}}",
          "primary": "{{colors.primary.dark.hex}}"
        },
        "customThemeSeedsLight": {
          "background": "{{colors.surface_container_low.light.hex}}",
          "foregroundOverride": "{{colors.on_surface.light.hex}}",
          "primary": "{{colors.primary.light.hex}}"
        },
        "themeMode": "{{ mode }}"
      }
    }
  '';

  # [Antigravity Agent Manager]
  antigravitySync = pkgs.writeShellScript "dms-antigravity-sync" ''
    set -eu
    src="${homeDir}/.cache/dms/antigravity-theme.json"
    cfg="${homeDir}/.gemini/config/config.json"
    [ -f "$src" ] && [ -f "$cfg" ] || exit 0

    case "$(${jq} -r '.userSettings.themeMode' "$src")" in
      light) mode=THEME_MODE_LIGHT ;;
      dark) mode=THEME_MODE_DARK ;;
      *) mode=THEME_MODE_INHERIT ;;
    esac

    tmp="$(mktemp "$cfg.tmp.XXXXXX")"
    ${jq} -s --arg mode "$mode" '
      .[0].userSettings.customThemeSeedsDark = .[1].userSettings.customThemeSeedsDark
      | .[0].userSettings.customThemeSeedsLight = .[1].userSettings.customThemeSeedsLight
      | .[0].userSettings.themeMode = $mode
      | .[0]
    ' "$cfg" "$src" > "$tmp"
    cmp -s "$cfg" "$tmp" || cat "$tmp" > "$cfg"
    rm -f "$tmp"
  '';

  # [VS Code-family Editors]
  vscodeThemeSync = pkgs.writeShellScript "dms-vscode-theme-sync" ''
    set -eu
    mode="''${1:-dark}"
    [ "$mode" = "light" ] || mode="dark"
    cache="${homeDir}/.cache/dms/vscode"
    active_src="$cache/NoctaliaTheme-$mode.json"
    [ -f "$active_src" ] || exit 0

    for ext in \
      "${homeDir}"/.vscode/extensions/noctalia.noctaliatheme-* \
      "${homeDir}"/.antigravity/extensions/noctalia.noctaliatheme-*; do
      [ -f "$ext/package.json" ] || continue
      mkdir -p "$ext/themes"

      dst="$ext/themes/NoctaliaTheme-color-theme.json"
      [ ! -L "$dst" ] || continue
      cmp -s "$dst" "$active_src" && continue
      tmp_theme="$(mktemp "$dst.XXXXXX")"
      cat "$active_src" > "$tmp_theme"
      mv -f "$tmp_theme" "$dst"
    done
  '';
in
{
  # [Matugen Templates]
  xdg.configFile."matugen/config.toml".text = lib.mkAfter ''

    [templates.antigravity_color_scheme]
    input_path = "${antigravityTemplate}"
    output_path = "${homeDir}/.cache/dms/antigravity-theme.json"
    post_hook = "${antigravitySync} >/dev/null 2>&1 || true"

    [templates.vscode_noctalia_dark]
    input_path = "${editorTemplate "dark"}"
    output_path = "${homeDir}/.cache/dms/vscode/NoctaliaTheme-dark.json"
    post_hook = "${vscodeThemeSync} {{ mode }} >/dev/null 2>&1 || true"

    [templates.vscode_noctalia_light]
    input_path = "${editorTemplate "light"}"
    output_path = "${homeDir}/.cache/dms/vscode/NoctaliaTheme-light.json"
    post_hook = "${vscodeThemeSync} {{ mode }} >/dev/null 2>&1 || true"
  '';
}
