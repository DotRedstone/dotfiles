# ---
# Module: Beacon Home Entry
# Description: 组装 dot 用户的共享环境与个人 Agent 工作区
# Scope: Home Manager
# ---

{ ... }:

{
  imports = [
    ./home-common.nix
    ./agent-workspace.nix
  ];

  # [Home State]
  home.username = "dot";
  home.homeDirectory = "/Users/dot";
}
