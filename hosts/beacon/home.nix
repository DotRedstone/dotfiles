# ---
# Module: Beacon Home Manager Environment
# Description: 为 agent 用户提供不覆盖现有配置文件的基础命令行工具
# Scope: Home Manager
# ---

{ pkgs, ... }:

{
  # [Home State]
  home.username = "agent";
  home.homeDirectory = "/Users/agent";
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
