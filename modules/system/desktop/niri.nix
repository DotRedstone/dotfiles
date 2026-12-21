# ---
# Module: Desktop - Niri
# Description: Niri compositor system-level enablement
# Scope: System
# Notes:
# - package 固定取 flake 输入的主线快照，而不是 pkgs.niri（nixpkgs 的 26.04 标签）。
#   home/dot/niri/config.kdl 里用的是 `max-bpc`，该配置项在 26.04 之后才进入主线，
#   改回 pkgs.niri 会直接导致配置解析失败。升级 flake 输入时需同时验证该文件的解析。
# ---

{ pkgs, inputs, ... }:
{
  programs.niri = {
    enable = true;
    useNautilus = false;
    # Alt+Tab 的范围提示由合成器直接绘制，KDL 只提供高亮与预览几何参数。
    package = inputs.niri.packages.${pkgs.stdenv.hostPlatform.system}.niri.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./niri-mru.patch ./niri-surface-colors.patch ];
    });
  };

  services.displayManager.defaultSession = "niri";
}
