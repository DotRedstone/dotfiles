# ---
# Module: Interactive Utilities
# Description: 提供按需启动的桌面诊断、日志和数据浏览工具
# Scope: Home Manager
# ---

{ config, pkgs, ... }:
let
  # Matugen 只写缓存，应用配置路径由 Home Manager 管理。
  generated = name: config.lib.file.mkOutOfStoreSymlink "${config.xdg.cacheHome}/${name}";
in
{
  home.packages = with pkgs; [
    # 锁定的 0.6.3 将发行名写作 isd-tui。保留 Python 元数据和导入检查。
    (isd.overridePythonAttrs (_: { pname = "isd-tui"; }))
    nix-tree
    dua
    lazydocker
    wiremix
    lnav
    jless
  ];

  xdg.configFile = {
    "wiremix/wiremix.toml".source = generated "warden-wiremix.toml";
    "lazydocker/config.yml".source = generated "warden-lazydocker.yml";
    "isd_tui/config.yaml".source = generated "warden-isd.yaml";
  };
}
