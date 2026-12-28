# ---
# Module: Warden Battery Protection
# Description: 通过 TM2309 固件管理固定 80% 充电保护
# Scope: System
# Notes:
# - 标准充电只在本次接电期间有效。更换 BIOS 后须先复核 WMAA。
# ---
{ lib, pkgs, ... }:
let
  run = "${pkgs.python3}/bin/python3 -I ${./xiaomi-charge.py}";
  actions = [
    "status"
    "protect"
    "full"
  ];
  service =
    action:
    lib.nameValuePair "warden-charge-${action}" {
      description = "Warden battery protection (${action})";
      wantedBy = lib.optional (action == "sync") "multi-user.target";
      after = [ "systemd-modules-load.service" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${run} ${action}";
        TimeoutStartSec = "12s";
        NoNewPrivileges = true;
        ProtectHome = true;
        ProtectSystem = "full";
        PrivateTmp = true;
        UMask = "0077";
      };
    };
in
{
  systemd.services = builtins.listToAttrs (map service (actions ++ [ "sync" ]));
  services.udev.extraRules = ''
    ACTION=="change", SUBSYSTEM=="power_supply", KERNEL=="ADP1", ATTR{online}=="0", RUN+="${pkgs.systemd}/bin/systemctl --no-block start warden-charge-protect.service"
    ACTION=="change", SUBSYSTEM=="power_supply", KERNEL=="ADP1", ATTR{online}=="1", RUN+="${pkgs.systemd}/bin/systemctl --no-block start warden-charge-sync.service"
  '';
  powerManagement.resumeCommands = ''
    ${pkgs.systemd}/bin/systemctl --no-block start warden-charge-sync.service
  '';

  # DMS 由用户管理器启动，不一定关联 logind 前台会话。只允许该用户启动固定动作。
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (subject.user === "dot" && action.id === "org.freedesktop.systemd1.manage-units" &&
          action.lookup("verb") === "start" &&
          ${
            builtins.toJSON (map (a: "warden-charge-${a}.service") actions)
          }.indexOf(action.lookup("unit")) >= 0)
        return polkit.Result.YES;
    });
  '';
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "warden-charge" ''
      set -eu
      case "''${1:-status}" in
        status|protect|full) ;;
        *) echo 'warden-charge [status|protect|full]' >&2; exit 64 ;;
      esac
      ${pkgs.systemd}/bin/systemctl --no-ask-password start "warden-charge-''${1:-status}.service"
      exec ${pkgs.coreutils}/bin/cat /run/warden-charge.state
    '')
  ];
}
