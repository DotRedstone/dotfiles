# ---
# Module: Beacon Home Entry
# Description: 组装 agent 用户的基础命令行与开发环境
# Scope: Home Manager
# ---

{ pkgs, ... }:

{
  imports = [ ./development.nix ];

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
