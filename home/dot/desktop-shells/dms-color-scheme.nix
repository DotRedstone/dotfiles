# ---
# Module: DMS Color Scheme Bridge
# Description: Propagates DMS light/dark mode to Antigravity
# Scope: Home Manager
# ---
# Notes:
# - Appends to matugen/config.toml with mkAfter; keep all [templates.*] sections contiguous.

{ pkgs, lib, config, ... }:
let
  homeDir = config.home.homeDirectory;
  jq = "${pkgs.jq}/bin/jq";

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
in
{
  xdg.configFile."matugen/config.toml".text = lib.mkAfter ''

    [templates.antigravity_color_scheme]
    input_path = "${./templates/antigravity.json}"
    output_path = "${homeDir}/.cache/dms/antigravity-theme.json"
    post_hook = "${antigravitySync} >/dev/null 2>&1 || true"
  '';
}
