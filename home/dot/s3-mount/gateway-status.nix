# ---
# Module: Warden Cloud Gateway Status
# Description: 在用户运行目录提供脱敏的服务器写回状态和 Drive 配额
# Scope: Home Manager
# ---

{
  config,
  lib,
  pkgs,
  ...
}:
let
  snapshot = pkgs.writeShellApplication {
    name = "warden-cloud-status";
    runtimeInputs = [
      pkgs.openssh
      pkgs.libnotify
    ];
    text = ''
      exec ${pkgs.python3}/bin/python3 ${./gateway-status.py} ${./gateway-snapshot.sh}
    '';
  };
in
lib.mkIf (config.warden.cloud.backend == "s3") {
  systemd.user.services.warden-cloud-status = {
    Unit = {
      Description = "Read cloud write-back status";
      After = [ "rclone-s3-mount.service" ];
      ConditionPathIsMountPoint = "%h/Cloud";
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${snapshot}/bin/warden-cloud-status";
      TimeoutStartSec = "48s";
      UMask = "0077";
    };
  };
  systemd.user.timers.warden-cloud-status = {
    Unit.Description = "Check cloud write-back without polling from the desktop shell";
    Timer = {
      OnActiveSec = "5s";
      OnUnitInactiveSec = "90s";
      AccuracySec = "10s";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
