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
    ./services
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  system.primaryUser = "dot";
  users.users.dot.home = "/Users/dot";

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
  };

  system.stateVersion = 5;
}
