# ---
# Module: CLI Tools Switchboard
# Description: 汇集基础命令、交互工具和网络工具
# Scope: Home Manager
# ---

{ ... }: {
  imports = [
    ./core.nix
    ./modern.nix
    ./code-colors.nix
    ./interactive.nix
    ./usage.nix
    ./network.nix
  ];
}
