# ---
# Module: Warden Wallpaper Schedule
# Description: 按本地时段调度山湖壁纸，仅在显式启用后接入 DMS。
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:
let
  cfg = config.warden.wallpaper;
  assets = "warden-wallpaper";
  scripts = pkgs.linkFarm "warden-wallpaper-scripts" {
    "scene.js" = ./scene.js;
    "schedule.js" = ./schedule.js;
  };
  command = pkgs.writeShellScriptBin "warden-wallpaper" ''
    set -eu
    umask 077
    state="''${XDG_STATE_HOME:-$HOME/.local/state}/warden-wallpaper"
    ${pkgs.coreutils}/bin/mkdir -p "$state"
    exec ${pkgs.util-linux}/bin/flock -w 15 "$state/lock" \
      ${pkgs.nodejs}/bin/node --preserve-symlinks-main ${scripts}/schedule.js "''${1:-}" \
      "${config.xdg.dataHome}/${assets}" "$state/owner.json"
  '';
in {
  options.warden.wallpaper.enable = lib.mkEnableOption "Warden 山湖壁纸时段调度";

  config = lib.mkIf cfg.enable {
    home.packages = [ command ];
    xdg.dataFile = lib.genAttrs
      (map (name: "${assets}/${name}.png") [ "Dawn" "Noon" "Sunset" "Night" ])
      (name: { source = ./. + "/${baseNameOf name}"; });

    systemd.user.services.warden-wallpaper = {
      Unit = {
        Description = "Select the current Warden landscape";
        After = [ "dms.service" ];
        Requisite = [ "dms.service" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${command}/bin/warden-wallpaper tick";
      };
    };

    systemd.user.timers.warden-wallpaper = {
      Unit = {
        Description = "Follow local Warden landscape boundaries";
        After = [ "dms.service" ];
        PartOf = [ "dms.service" ];
      };
      Timer = {
        # DMS 在通知就绪后异步加载壁纸组件，启动时仅延后检查一次。
        OnActiveSec = "15s";
        OnCalendar = "*-*-* 05,08,17,20:00:00";
        OnTimezoneChange = true;
        OnClockChange = true;
        AccuracySec = "1s";
      };
      Install.WantedBy = [ "dms.service" ];
    };
  };
}
