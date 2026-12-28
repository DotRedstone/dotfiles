# ---
# Module: Hardware - Power
# Description: Power profiles, thermal control, and battery monitoring
# Scope: System
# ---

{ pkgs, ... }:
let
  autoProfileScript = pkgs.writeShellScript "power-profile-auto" ''
    set -eu
    ac_online="$(cat /sys/class/power_supply/ADP1/online 2>/dev/null || echo 1)"
    if [ "$ac_online" = "0" ]; then
      exec ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set power-saver
    else
      exec ${pkgs.power-profiles-daemon}/bin/powerprofilesctl set balanced
    fi
  '';
in
{
  # 低电量时提前休眠：休眠镜像约 12 GB，电池健康度约 80%，默认 2% 的余量不足以
  # 写完镜像，曾因写入中途断电导致下次启动找不到镜像、会话丢失。
  # HybridSleep 已在 systemd-sleep 中禁用，此处直接使用 Hibernate。
  services.upower = {
    enable = true;
    percentageLow = 20;
    percentageCritical = 10;
    percentageAction = 6;
    criticalPowerAction = "Hibernate";
  };
  services.power-profiles-daemon.enable = true;
  services.thermald.enable = true; # Meteor Lake thermal control

  # Hide the buggy bitland-mifs-wmi ACPI platform_profile sysfs from
  # power-profiles-daemon so it reliably uses the native intel_pstate driver.
  systemd.services.power-profiles-daemon.serviceConfig.InaccessiblePaths = [
    "-/sys/firmware/acpi/platform_profile"
    "-/sys/firmware/acpi/platform_profile_choices"
  ];

  # 拔电自动切 power-saver、插电恢复 balanced，避免离电忘切档导致激进睿频耗电。
  systemd.services.power-profile-auto = {
    description = "Sync power profile with AC adapter state (ADP1)";
    after = [ "power-profiles-daemon.service" ];
    wants = [ "power-profiles-daemon.service" ];
    # 电源守护进程排在 multi-user.target 之后，挂回该目标会形成启动环路。
    wantedBy = [ "graphical.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${autoProfileScript}";
    };
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", KERNEL=="ADP1", ATTR{online}=="0", RUN+="${pkgs.systemd}/bin/systemctl --no-block start power-profile-auto.service"
    SUBSYSTEM=="power_supply", KERNEL=="ADP1", ATTR{online}=="1", RUN+="${pkgs.systemd}/bin/systemctl --no-block start power-profile-auto.service"
  '';
}
