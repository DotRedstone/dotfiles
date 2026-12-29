# ---
# Module: Fcitx5 Rounded Fallback
# Description: 在桌面首次取色前为圆角候选框提供明暗两套底色
# Scope: Theme
# ---

{ lib, pkgs, ... }:
let
  # 首次取色前使用本地三文件模板，避免依赖用户目录中尚未生成的图片。
  palettes = {
    light = {
      surface_container_high = "#ece6f0";
      on_surface = "#1d1b20";
      outline_variant = "#cac4d0";
      primary = "#6750a4";
      primary_container = "#eaddff";
      on_primary_container = "#21005d";
    };
    dark = {
      surface_container_high = "#2b2930";
      on_surface = "#e6e0e9";
      outline_variant = "#49454f";
      primary = "#d0bcff";
      primary_container = "#4f378b";
      on_primary_container = "#eaddff";
    };
  };
  render = mode:
    let
      palette = palettes.${mode};
      keys = builtins.attrNames palette;
      replace = builtins.replaceStrings
        (map (role: "{{colors.${role}.${mode}.hex}}") keys)
        (map (role: palette.${role}) keys);
    in
    map (file:
      let
        source = ./templates + "/noctalia-dynamic-rounded-${mode}/${file}.template";
        text = replace (builtins.readFile source);
      in
      {
        name = "share/fcitx5/themes/fcitx5-dynamic-rounded-${mode}/${file}";
        path = assert lib.assertMsg (!(lib.hasInfix "{{" text)) "缺少 Fcitx5 回退色值：${file}";
          pkgs.writeText file text;
      }
    ) [ "panel.svg" "highlight.svg" "theme.conf" ];
in
{
  # XDG_DATA_DIRS 的优先级低于用户目录，Matugen 可以正常发布和替换动态主题。
  home.packages = [
    (pkgs.linkFarm "fcitx5-rounded-fallback" (lib.concatMap render (builtins.attrNames palettes)))
  ];
}
