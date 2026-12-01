# ---
# Module: Persist Snapshots
# Description: Daily Btrfs snapshots of @persist subvolume for data protection
# Scope: System
# Notes:
# - 快照位于 Btrfs 顶层的 persist_snapshots 目录，清理范围仅限该目录中的时间戳子卷。
# ---

{ config, lib, pkgs, ... }: {
  # [Persist Backup Service]
  systemd.services.persist-snapshot = {
    description = "Snapshot @persist subvolume for data recovery";
    serviceConfig.Type = "oneshot";
    path = with pkgs; [ coreutils util-linux btrfs-progs ];
    script = ''
      set -euo pipefail
      export LC_ALL=C

      mkdir -p /btrfs_tmp
      # 使用 /persist 同一设备的顶层子卷，避免文件系统 UUID 冲突或默认子卷变化。
      mount -t btrfs -o subvolid=5 ${lib.escapeShellArg config.fileSystems."/persist".device} /btrfs_tmp
      trap 'umount /btrfs_tmp' EXIT

      timestamp=$(date "+%Y-%m-%d_%H:%M:%S")
      snapshot_dir=/btrfs_tmp/persist_snapshots
      mkdir -p "$snapshot_dir"
      btrfs subvolume snapshot -r /btrfs_tmp/@persist "$snapshot_dir/$timestamp"

      # 至少保留最近 10 份，同时保留 7 天内全部快照（两者取并集）
      min_keep=10
      cutoff=$(date -d "7 days ago" "+%Y-%m-%d_%H:%M:%S")
      snapshots=()
      for path in "$snapshot_dir"/*; do
        name="''${path##*/}"
        if [[ "$name" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] &&
          btrfs subvolume show "$path" >/dev/null 2>&1; then
          snapshots+=("$name")
        fi
      done
      for ((i = 0; i < ''${#snapshots[@]} - min_keep; i++)); do
        if [[ "''${snapshots[i]}" < "$cutoff" ]]; then
          btrfs subvolume delete "$snapshot_dir/''${snapshots[i]}"
        fi
      done
    '';
  };

  # [Daily Timer]
  systemd.timers.persist-snapshot = {
    description = "Daily @persist snapshot timer";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
    };
  };
}
