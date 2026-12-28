# ---
# Module: Antigravity CLI
# Description: Official Antigravity terminal CLI (agy) from nixpkgs
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  home.packages = [
    pkgs.antigravity-cli
  ];
}
