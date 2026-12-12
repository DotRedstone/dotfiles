# ---
# Module: Hopper Storage Switchboard
# Description: Unified entry point for OpenList, RustFS, and Rclone SFTP storage services
# Scope: Host
# ---

{ ... }: {
  imports = [
    ./openlist.nix
    ./rclone-sftp.nix
    ./rustfs.nix
  ];
}
