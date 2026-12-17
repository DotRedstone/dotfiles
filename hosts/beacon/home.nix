# ---
# Module: Beacon Home Entry
# Description: 组装 dot 用户的命令行、开发环境与 Agent 工作区
# Scope: Home Manager
# ---

{ pkgs, ... }:

{
  imports = [
    ./development.nix
    ./agent-workspace.nix
  ];

  # [Home State]
  home.username = "dot";
  home.homeDirectory = "/Users/dot";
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
