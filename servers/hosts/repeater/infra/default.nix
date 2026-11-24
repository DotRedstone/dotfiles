# ---
# Module: Repeater Infra Switchboard
# Description: Import networking, monitoring, and ingress infrastructure for repeater
# Scope: Host
# ---

{ ... }: {
  imports = [
    ./easytier.nix
    ./komari.nix
    ./nginx.nix
  ];
}
