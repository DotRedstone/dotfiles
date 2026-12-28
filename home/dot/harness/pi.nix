# ---
# Module: Pi Coding Agent
# Description: Pi terminal coding agent CLI
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  home.packages = [
    pkgs.pi-coding-agent
  ];
}
