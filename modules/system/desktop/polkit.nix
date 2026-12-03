# ---
# Module: Desktop - Polkit
# Description: Polkit authentication agent and user service
# Scope: System
# ---

{ pkgs, ... }: {
  # polkit_gnome 自带 XDG autostart，由 systemd-xdg-autostart-generator 在图形会话内自动拉起，
  # 无需再额外定义同功能的 systemd.user.services，避免双实例抢占认证代理注册。
  environment.systemPackages = [
    pkgs.polkit_gnome
    pkgs.kdePackages.kio-admin
  ];
}
