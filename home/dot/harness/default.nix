# ---
# Module: Harness Switchboard
# Description: Unified entry point for agent runtimes and coding agent CLIs
# Scope: Home Manager
# ---

{ ... }: {
  imports = [
    ./herdr.nix
    ./orca.nix
    ./ovis.nix
    ./skillshare.nix
    ./claude-code.nix
    ./ccode.nix
    ./codex.nix
    ./cursor.nix
    ./pi.nix
    ./agy.nix
    ./dsh.nix
  ];
}
