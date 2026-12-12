# ---
# Module: Hopper Rclone SFTP Gateway
# Description: Loopback-only rclone serve sftp instance exposing Google Drive via dot SSH keys
# Scope: Host
# ---

{ config, ... }: {
  dot.services.rcloneSftp = {
    enable = true;
    listenAddress = "127.0.0.1:2022";
    authorizedKeys = config.users.users.dot.openssh.authorizedKeys.keys;
  };
}
