# ---
# Module: Network - Clash Verge
# Description: Clash Verge Rev proxy client with TUN mode support
# Scope: System
# ---

# Notes:
# - Use serviceMode instead of tunMode so the GUI binary does not run under AT_SECURE,
#   which would otherwise strip GIO_EXTRA_MODULES/dconf and block portal theme sync.

{ lib, ... }: {
  # [Proxy Client - Clash Verge Rev]
  programs.clash-verge = {
    enable = true;
    serviceMode = true;
    tunMode = false;
    autoStart = false;
  };

  networking.firewall.checkReversePath = lib.mkDefault "loose";
}
