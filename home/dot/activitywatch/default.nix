# ---
# Module: ActivityWatch Services
# Description: Runs local ActivityWatch screen-time collection for DMS summaries
# Scope: Home Manager
# Notes:
# - ActivityWatch data is sensitive; do not add its data directory to persistence without a separate review.
# - Keep the server bound to 127.0.0.1 and do not enable browser watchers here.
# ---

{ pkgs, ... }:
let
  # 0.14.2 的子模块有各自的 Python 版本号，源码仍跟随 nixpkgs 的整套发布。
  component = package: version:
    if package.version == "0.14.2" then
      package.overridePythonAttrs { inherit version; }
    else
      package;
  activitywatch = pkgs.activitywatch.override {
    aw-qt = component pkgs.aw-qt "0.1.0";
    aw-watcher-afk = component pkgs.aw-watcher-afk "0.2.0";
    aw-watcher-window = component pkgs.aw-watcher-window "0.2.0";
  };
in
{
  home.packages = [
    activitywatch
    pkgs.awatcher
  ];

  systemd.user.services.activitywatch-server = {
    Unit = {
      Description = "ActivityWatch local server";
      After = [ "graphical-session.target" ];
      StartLimitIntervalSec = 300;
      StartLimitBurst = 5;
    };

    Service = {
      ExecStart = "${activitywatch}/bin/aw-server --host 127.0.0.1 --port 5600 --no-legacy-import";
      Restart = "on-failure";
      RestartSec = "10s";
    };

    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  systemd.user.services.awatcher = {
    Unit = {
      Description = "ActivityWatch Wayland window and AFK watcher";
      After = [ "graphical-session.target" "activitywatch-server.service" ];
      Wants = [ "activitywatch-server.service" ];
      StartLimitIntervalSec = 300;
      StartLimitBurst = 5;
    };

    Service = {
      ExecStart = "${pkgs.awatcher}/bin/awatcher --host 127.0.0.1 --port 5600 --idle-timeout 180";
      Restart = "on-failure";
      RestartSec = "10s";
    };

    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };
}
