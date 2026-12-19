# ---
# Module: System Switchboard
# Description: Unified entry point for all system-level modules
# Scope: System
# ---

{ ... }: {
  imports = [
    ./nix               # Flake & Package settings
    ./boot              # Rollback & Bootloader
    ./persistence       # Warden Vault
    ./persist-snapshots.nix # Persist Data Protection
    ./coredump.nix      # Coredump storage limits
    ./users             # dot's Identity
    ./i18n              # Locale & Input
    ./input-automation.nix # Wayland virtual input
    ./hardware          # Power, Audio, Bluetooth
    ./network           # Connectivity
    ./desktop           # Niri & Graphics
    ./chrome.nix        # Chrome policy defaults
    ./fonts.nix         # Typography
    ./virtualization    # Docker & KVM
    ./gaming            # Steam & Gaming platforms
    ./dev.nix           # Development tools
    ./1password.nix     # 1Password GUI & CLI
  ];
}
