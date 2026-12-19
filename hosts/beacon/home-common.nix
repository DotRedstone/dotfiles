# ---
# Module: Beacon Common Home
# Description: 为 beacon 本地用户共享基础命令行工具与开发环境
# Scope: Home Manager
# ---

{ pkgs, ... }:

{
  imports = [
    ./development.nix
  ];

  # [Home State]
  home.stateVersion = "24.11";

  # [CLI Packages]
  home.packages = with pkgs; [
    # Shell & Navigation
    fd
    ripgrep
    fzf
    jq
    tmux
    htop
    btop
    tree

    # Networking & Dev Tools
    curl
    wget
    git
    rsync
  ];
}
