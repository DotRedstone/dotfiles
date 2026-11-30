# ---
# Module: Warden Host Entry
# Description: Main host profile for Warden (Redmi Book Pro 16 2024)
# Scope: Host
# ---

{ ... }: {
  imports = [
    ./hardware-configuration.nix
    ./mounts.nix
    ../../modules/system
  ];

  # [Identity]
  networking.hostName = "warden";

  # [Boot]
  # 使用 nvme0n1p5 的 PARTUUID，避免与同 UUID 的 nvme0n1p2 冲突导致休眠失败
  boot.resumeDevice = "/dev/disk/by-partuuid/7a751920-6e38-41c6-8c88-0b994ae71818";
  # Graphics patch for Intel Ultra 7 155H (Arc GPU) - Using i915 for stable sleep/suspend
  boot.kernelParams = [
    "i915.force_probe=7d85"
    "i915.enable_psr=0"
    "i915.enable_dc=0"
    "resume_offset=1696632"
  ];

  # [Power]
  # This machine currently exposes only s2idle for suspend. Recent logs show the
  # system entering s2idle after a short power-key press and never logging a
  # resume, so keep blank/lock actions separate from real suspend.
  services.logind.settings.Login = {
    HandlePowerKey = "lock";
    HandlePowerKeyLongPress = "poweroff";
    HandleLidSwitch = "lock";
    HandleLidSwitchExternalPower = "lock";
    HandleLidSwitchDocked = "ignore";
    IdleAction = "ignore";
  };

  systemd.sleep.settings.Sleep = {
    AllowSuspend = false;
    AllowHibernation = true;
    AllowHybridSleep = false;
    AllowSuspendThenHibernate = false;
  };

  # [Storage]
  # Swap device defined here; mount points are in mounts.nix
  swapDevices = [
    {
      device = "/swap/swapfile";
    }
  ];

  system.stateVersion = "24.11";
}
