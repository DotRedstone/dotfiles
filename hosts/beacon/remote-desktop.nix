# ---
# Module: Beacon Remote Desktop
# Description: 通过 Homebrew 安装 RustDesk 远程桌面客户端
# Scope: Host
# Notes:
# - nixpkgs 的 RustDesk 包不支持 Darwin；首次切换前须安装 Homebrew。
# - macOS 远程控制权限由用户在系统设置中授权。
# ---

{ ... }:

{
  homebrew = {
    enable = true;
    user = "agent";
    casks = [ "rustdesk" ];
    onActivation.cleanup = "none";
  };
}
