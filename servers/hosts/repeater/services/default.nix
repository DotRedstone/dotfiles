# ---
# Module: Repeater Services Switchboard
# Description: Import hosted application gateways on repeater
# Scope: Host
# ---

{ ... }: {
  imports = [
    ./coding2api.nix
    ./hydro.nix
    ./rustdesk.nix
  ];
}
