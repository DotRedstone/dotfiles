# ---
# Module: Pi Coding Agent
# Description: Pi terminal coding agent CLI
# Scope: Home Manager
# ---

{ lib, pkgs, ... }: {
  home.packages = [
    pkgs.pi-coding-agent
  ];

  # herdr 安装扩展前会检查该目录是否存在，且需要可写权限。
  home.activation.ensurePiExtensionsDir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    mkdir -p "$HOME/.pi/agent/extensions"
  '';
}
