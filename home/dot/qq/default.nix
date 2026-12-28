# ---
# Module: QQ
# Description: Installs Tencent QQ with libsecret password-store support
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  # nixpkgs 尚未同步 3.2.36，临时覆写官方最新 Linux deb；上游跟进后可移除 overrideAttrs。
  qq = (pkgs.qq.override {
    # 显式启用原生 Wayland 与 text-input-v3，避免未继承 NIXOS_OZONE_WL 时回退到 XWayland/XIM 导致快速打字漏字母。
    commandLineArgs = "--password-store=gnome-libsecret --ozone-platform=wayland --enable-features=WaylandWindowDecorations --enable-wayland-ime=true --wayland-text-input-version=3";
  }).overrideAttrs (finalAttrs: old: {
    version = "3.2.36-2026-12-02";
    # QQ 自带的 librtmp.so 依赖 Nettle 3 的 libnettle.so.8 和 libhogweed.so.6。
    buildInputs = old.buildInputs ++ [ pkgs.nettle_3 ];
    src = old.passthru.fetchqq
      "https://qqdl.gtimg.cn/qqfile/QQNTV2/9.9.38/release/94678ac2/QQ_3.2.36_261202_amd64_01.deb"
      "sha256-opS/qGqhxmBzSgYTAe4/45szSdcHzSf3u68Ms9ZiHsk=";
  });
in {
  imports = [ ./theme.nix ];
  home.packages = [ qq ];
}
