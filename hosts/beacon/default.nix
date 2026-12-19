# ---
# Module: Beacon Host Entry
# Description: 为 Apple Silicon Mac mini 组装可逐步接管的基础系统环境
# Scope: Host
# ---

{ ... }:

{
  imports = [
    ./headless.nix
    ./remote-desktop.nix
    ./agents.nix
    ./services
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";
  nixpkgs.config.allowUnfree = true;

  system.primaryUser = "dot";
  users.users.dot.home = "/Users/dot";
  users.users.dawn.home = "/Users/dawn";

  # Determinate Nix 自行管理 nix-daemon 与 nix.conf，禁用 nix-darwin 接管以免激活冲突
  nix.enable = false;

  system.stateVersion = 5;
}
