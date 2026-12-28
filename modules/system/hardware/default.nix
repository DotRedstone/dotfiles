# ---
# Module: Hardware Switchboard
# Description: Unified entry point for atomized hardware service modules
# Scope: System
# ---

{ ... }: {
  imports = [
    ./audio.nix
    ./bluetooth.nix
    ./display-ddc.nix
    ./fingerprint.nix
    ./power.nix
    ./tools.nix
    ./xiaomi-fan.nix
    ./xiaomi-charge.nix
  ];
}
