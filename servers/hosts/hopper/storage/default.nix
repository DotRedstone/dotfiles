# ---
# Module: Hopper Storage Switchboard
# Description: 组装 OpenList、RustFS 和 rclone S3 存储服务
# Scope: Host
# ---

{ ... }: {
  imports = [
    ./openlist.nix
    ./rclone-s3.nix
    ./rustfs.nix
  ];
}
