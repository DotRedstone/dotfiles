# ---
# Module: Desktop Shells Switchboard
# Description: DMS shell, plugins and application theme integration
# Scope: Home Manager
# ---

{ ... }: {
  imports = [
    ./dms.nix
    ./warden/wallpaper/schedule.nix
    ./dms-templates.nix
    ./dms-plugin-patches.nix
    ./dms-color-scheme.nix
  ];
}
