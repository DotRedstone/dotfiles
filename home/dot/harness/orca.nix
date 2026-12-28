# ---
# Module: Orca IDE
# Description: 安装 Orca IDE 并用 Matugen 生成原生明暗主题数据
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:
let
  dir = "${config.xdg.dataHome}/warden-orca";
  modes = [ "light" "dark" ];
  manifest = {
    manifestVersion = 2;
    id = "warden-md3e";
    name = "Warden MD3E";
    version = "0.1.0";
    description = "Warden 的壁纸取色主题";
    engines.orca = ">=1.4.246";
    execution = "data";
    contributes.themes = map (mode: {
      id = "warden-md3e-${mode}";
      title = "Warden MD3E ${if mode == "dark" then "Dark" else "Light"}";
      path = "themes/${mode}.json";
    }) modes;
  };

  # 应用主题和聊天区域同用一组颜色角色。终端与代码高亮沿用各自配置。
  roles = {
    background = "surface_container_low";
    foreground = "on_surface";
    editor-surface = "surface";
    card = "surface_container";
    popover = "surface_container_high";
    popover-foreground = "on_surface";
    primary = "primary";
    primary-foreground = "on_primary";
    secondary = "secondary_container";
    secondary-foreground = "on_secondary_container";
    muted = "surface_container_high";
    muted-foreground = "on_surface_variant";
    accent = "primary_container";
    accent-foreground = "on_primary_container";
    border = "outline_variant";
    input = "surface_container_highest";
    ring = "primary";
    sidebar = "surface_container";
    sidebar-border = "surface_container_high";
    sidebar-foreground = "on_surface";
    tab-bar = "surface_container";
    tab-active = "primary_container";
    tab-active-foreground = "on_primary_container";
    tab-active-indicator = "primary";
    tab-inactive = "surface_container";
    tab-inactive-foreground = "on_surface_variant";
    worktree-sidebar-active = "secondary_container";
    worktree-sidebar-foreground = "on_surface";
    chat-muted-foreground = "on_surface_variant";
    chat-user-message = "surface_container_high";
    chat-code-block = "surface_container";
    chat-selection = "primary_container";
    chat-selection-foreground = "on_primary_container";
  };
  palette = mode: {
    schemaVersion = 1;
    base = mode;
    tokens = lib.mapAttrs' (name: role:
      lib.nameValuePair "--${name}" "{{colors.${role}.${mode}.hex}}"
    ) roles;
  };
  output = key: path: value: ''
    [templates.warden_orca_${key}]
    input_path = "${pkgs.writeText "warden-orca-${key}.json" (builtins.toJSON value)}"
    output_path = "${dir}/${path}"
  '';
in
{
  home.packages = [ (pkgs.callPackage ./orca-package.nix { }) ];

  xdg.configFile."matugen/config.toml".text = lib.mkAfter (
    lib.concatMapStrings (mode: output mode "themes/${mode}.json" (palette mode)) modes
    + output "manifest" "orca-plugin.json" manifest
  );
}
