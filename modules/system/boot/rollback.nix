# ---
# Module: Boot - Rollback
# Description: Initrd service for Btrfs stateless root rollback
# Scope: System
# Notes:
# - 回滚只在根设备顶层操作 @、@blank 和 old_roots。
# - 使用 GNU mv 原子交换两个子卷，避免根子卷短暂缺失。
# ---

{ config, lib, pkgs, ... }: {
  # [Btrfs Impermanence Rollback]
  boot.initrd.supportedFilesystems = [ "btrfs" ];
  boot.initrd.systemd.services.warden-rollback = {
    description = "Warden Btrfs Impermanence Rollback";
    wantedBy = [ "initrd.target" ];
    after = [
      "initrd-root-device.target"
      "systemd-hibernate-resume.service"
    ];
    before = [ "sysroot.mount" ];
    unitConfig.DefaultDependencies = "no";
    serviceConfig.Type = "oneshot";
    path = with pkgs; [
      coreutils
      util-linux
      btrfs-progs
    ];
    script = ''
      set -euo pipefail
      mkdir -p /btrfs_tmp
      mount -t btrfs -o subvolid=5 ${lib.escapeShellArg config.fileSystems."/".device} /btrfs_tmp
      trap 'umount /btrfs_tmp' EXIT

      (
        cd /btrfs_tmp
        ${builtins.readFile ./rotate-root.sh}
      )
    '';
  };
}
