# ---
# Module: Telegram
# Description: 安装 Telegram Desktop 客户端
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  # [Packages]
  home.packages = [ pkgs.telegram-desktop ];
}
