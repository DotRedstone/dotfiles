# ---
# Module: Cloud Mount
# Description: 选择 Google Drive 分目录挂载或 S3 回退
# Scope: Home Manager
# ---

{ lib, ... }:
{
  imports = [
    ./drive.nix
    ./folders.nix
    ./s3.nix
    ./progress-notifier.nix
    ./gateway-status.nix
  ];

  options.warden.cloud.backend = lib.mkOption {
    type = lib.types.enum [
      "drive"
      "s3"
    ];
    default = "drive";
    description = "云盘后端。切换前确认本机写回队列已清空。";
  };
}
