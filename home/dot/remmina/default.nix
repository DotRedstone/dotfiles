# ---
# Module: App - Remmina
# Description: 安装 Remmina 远程桌面客户端（VNC/RDP）
# Scope: Home Manager
# ---

{ pkgs, ... }:
{
  home.packages = [ pkgs.remmina ];
}
