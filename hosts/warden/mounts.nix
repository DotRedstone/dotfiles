# ---
# Module: Warden Mounts
# Description: Btrfs subvolume layout and mount options for Warden
# Scope: Host
# Notes:
# - Subvolume names must match Btrfs partition structure
# - neededForBoot is critical for Impermanence support
# ---

{ lib, ... }:
let
  # 使用 nvme0n1p5 的 PARTUUID，避免与同 UUID 的 nvme0n1p2 冲突
  ssd = "/dev/disk/by-partuuid/7a751920-6e38-41c6-8c88-0b994ae71818";
  efi = "/dev/disk/by-uuid/624B-904B";
  btrfsOptions = [ "compress=zstd" "noatime" ];
in {
  # [Btrfs Subvolumes]
  fileSystems."/" = lib.mkForce {
    device = ssd;
    fsType = "btrfs";
    options = [ "subvol=@" ] ++ btrfsOptions;
  };

  fileSystems."/home" = lib.mkForce {
    device = ssd;
    fsType = "btrfs";
    options = [ "subvol=@home" ] ++ btrfsOptions;
    neededForBoot = true; # Must be true for early user login
  };

  fileSystems."/nix" = lib.mkForce {
    device = ssd;
    fsType = "btrfs";
    options = [ "subvol=@nix" ] ++ btrfsOptions;
  };

  fileSystems."/persist" = lib.mkForce {
    device = ssd;
    fsType = "btrfs";
    options = [ "subvol=@persist" ] ++ btrfsOptions; # Must NOT include 'ro'
    neededForBoot = true; # Critical for Impermanence: must be true
  };

  fileSystems."/var/log" = lib.mkForce {
    device = ssd;
    fsType = "btrfs";
    options = [ "subvol=@log" ] ++ btrfsOptions;
    neededForBoot = true;
  };

  # [Special Subvolumes]
  fileSystems."/swap" = lib.mkForce {
    device = ssd;
    fsType = "btrfs";
    options = [ "subvol=@swap" "noatime" ];
  };

  # [EFI Partition]
  fileSystems."/boot" = lib.mkForce {
    device = efi;
    fsType = "vfat";
    options = [ "fmask=0022" "dmask=0022" ];
  };
}
