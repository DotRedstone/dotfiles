# ---
# Module: Core CLI Tools
# Description: Essential POSIX utilities and archiving tools
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  home.packages = with pkgs; [
    # [Archiving]
    zip
    unzip
    p7zip
    xz
    gnutar

    # [System Utilities]
    rsync
    file
    which
    tree
    gnused
    fastfetch
    evtest         # 输入设备诊断

    # [Disk & Partitioning]
    udiskie        # 移动存储设备管理
    gptfdisk       # sgdisk (GPT 分区表)
    parted         # parted + partprobe
    btrfs-progs    # mkfs.btrfs / btrfs 子卷与快照
  ];
}
