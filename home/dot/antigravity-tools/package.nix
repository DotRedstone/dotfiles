# ---
# Module: Antigravity Tools Package
# Description: Antigravity 多账号管理/切换客户端，从上游 AppImage 打包
# Scope: Home Manager
# Notes:
# - 上游只发布 .deb/.rpm/.AppImage，没有 Nix 包，这里按仓库既有的
#   appimageTools.wrapType2 方式封装（同 grok-bot / workbuddy）。
# - 版本升级时要同时替换 version 与 hash，并从 release 资源名确认 amd64.AppImage 仍在。
# ---

{ pkgs }:
let
  pname = "antigravity-tools";
  # 5.0.5 预览版包含账号切换后会话状态回退的修复；正式版发布后再评估切回稳定版。
  version = "5.0.5-beta.8";

  src = pkgs.fetchurl {
    url = "https://github.com/lbjlaq/Antigravity-Manager/releases/download/v${version}/Antigravity.Tools_${version}_amd64.AppImage";
    hash = "sha256-Y0H+4vtIdSM+ciugH4c2pAARNWKEQ/dyzUXu/XHolK8=";
  };

  extracted = pkgs.appimageTools.extract {
    inherit pname version src;
  };
in
pkgs.appimageTools.wrapType2 {
  inherit pname version src;

  # 上游在 Wayland 下按 /usr/lib 路径探测 AppIndicator；在 FHS 环境中提供库，
  # 使关闭窗口后仍可从托盘恢复，不强制跳过上游的兼容性检查。
  extraPkgs = pkgs: [
    pkgs.libgpg-error
    pkgs.libayatana-appindicator
  ];

  extraInstallCommands = ''
    install -m 444 -D "${extracted}/Antigravity Tools.desktop" \
      $out/share/applications/antigravity-tools.desktop
    install -m 444 -D "${extracted}/antigravity-tools.png" \
      $out/share/icons/hicolor/512x512/apps/antigravity-tools.png
  '';
}
