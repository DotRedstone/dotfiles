# ---
# Module: Development Entry
# Description: Aggregated development environments for Warden
# Scope: Home Manager
# ---

{
  imports = [
    ./cpp.nix
    ./go.nix
    ./java.nix
    ./kernel.nix
    ./node.nix
    ./python.nix
    ./scripts-runtime.nix
  ];
}
