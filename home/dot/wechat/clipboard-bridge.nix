# ---
# Module: WeChat X11 Clipboard Bridge
# Description: 在 xwayland-satellite 环境下仅清洗 X11→Wayland 受损文本，非 satellite 环境回退双向剪贴板同步
# Scope: Home Manager
# Notes:
# - 微信 4.x 的 launcher 硬编码 QT_QPA_PLATFORM=xcb，且闭包内没有 qtwayland 平台插件，
#   无法改为原生 Wayland。
# - xwayland-satellite 0.8.3 已原生桥接 Wayland↔X11；此时 xwayclip 若仍推 Wayland→X11，
#   会触发回弹取消源窗口的 wl_data_source 并重排 MIME 顺序。因此检测到 xwayland-satellite
#   时仅保留 X11→Wayland UTF-8 清洗，并忽略 satellite 代理窗口。
# - 两端捕获均丢弃丢失全部纯文本 target 的残缺快照，避免覆写主剪贴板。
# ---

{ pkgs, inputs, ... }:
let
  xwayclip = inputs.xwayclip.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./xwayclip.patch ];
  });
in
{
  home.packages = [ xwayclip ];

  systemd.user.services.wechat-x11-clipboard-bridge = {
    Unit = {
      Description = "Bidirectional X11/Wayland clipboard sync (xwayclip)";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };

    Service = {
      ExecStart = "${xwayclip}/bin/xwayclip";
      Restart = "on-failure";
      RestartSec = 2;
    };

    Install.WantedBy = [ "graphical-session.target" ];
  };
}
