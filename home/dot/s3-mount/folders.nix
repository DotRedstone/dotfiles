# ---
# Module: Warden Drive Folders
# Description: 定时同步资料目录、挂载 Share 并校验单向备份
# Scope: Home Manager
# Notes:
# - Documents 和 Pictures 保留系统持久化挂载。双向同步会传播删除，旧版本独立存放。
# ---
{ config, lib, pkgs, ... }:
let
  source = config.sops.templates."rclone-gdrive.conf".path;
  folders = [ "Music" "Videos" "Pictures" "Archive" "Documents" "Backups" ];
  job = name: "warden-sync-${name}";
  dependencies = [ "sops-nix.service" "network-online.target" ];
  share = pkgs.writeShellApplication {
    name = "warden-share";
    runtimeInputs = [ pkgs.util-linux pkgs.coreutils ];
    text = ''
      dest="$HOME/Share"
      if [[ -L "$dest" ]] || mountpoint -q "$dest"; then exit 1; fi
      mkdir -p "$dest"
      install -m 0600 "${source}" "$RUNTIME_DIRECTORY/drive.conf"
      exec ${pkgs.rclone}/bin/rclone mount warden-drive,root_folder_id=root:Share "$dest" \
        --config "$RUNTIME_DIRECTORY/drive.conf" --cache-dir "$HOME/.cache/warden-share" \
        --vfs-cache-mode full --vfs-cache-max-size 4G --vfs-cache-max-age 24h \
        --vfs-write-back 5s --dir-cache-time 10m --poll-interval 1m --drive-skip-shortcuts \
        --rc --rc-no-auth --rc-addr "unix://$RUNTIME_DIRECTORY/rc.sock"
    '';
  };
in
lib.mkIf (config.warden.cloud.backend == "drive") {
  systemd.user.services = lib.listToAttrs (map (name: lib.nameValuePair (job name) {
    Unit = {
      Description = "Google Drive – ${name}";
      After = dependencies;
      Wants = dependencies;
    };
    Service = {
      Type = "oneshot";
      RuntimeDirectory = job name;
      RuntimeDirectoryMode = "0700";
      Environment = [ "PATH=${lib.makeBinPath [ pkgs.rclone pkgs.util-linux pkgs.psmisc ]}" ];
      ExecStart = "${pkgs.python3}/bin/python3 ${./folder-sync.py} ${name} ${./folders.rules} ${source}";
      UMask = "0077";
      Nice = 12;
      IOWeight = 25;
      TimeoutStartSec = "infinity";
      TimeoutStopSec = "2min";
      KillSignal = "SIGINT";
    };
  }) folders) // {
    warden-drive-activity = {
      Unit.Description = "Local Drive transfer history for DMS";
      Service = {
        ExecStart = "${pkgs.python3}/bin/python3 -B ${./activity.py}";
        UMask = "0077";
        Restart = "on-failure";
        RestartSec = "5s";
        Nice = 12;
      };
      Install.WantedBy = [ "default.target" ];
    };
    warden-share = {
      Unit = {
        Description = "Google Drive at ~/Share";
        After = dependencies;
        Wants = dependencies;
      };
      Service = {
        Type = "notify";
        RuntimeDirectory = "warden-share";
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
        Environment = [ "PATH=/run/wrappers/bin:${pkgs.fuse3}/bin:/run/current-system/sw/bin" ];
        ExecStart = "${share}/bin/warden-share";
        ExecStop = "/run/wrappers/bin/fusermount3 -u %h/Share";
        Restart = "on-failure";
        RestartSec = "30s";
        TimeoutStartSec = "3min";
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
  systemd.user.timers = lib.listToAttrs (lib.imap0 (index: name: lib.nameValuePair (job name) {
    Unit.Description = "Schedule Google Drive – ${name}";
    Timer = {
      OnActiveSec = "${toString (10 + index * 12)}s";
      OnUnitInactiveSec = if name == "Backups" then "30min" else "15min";
      AccuracySec = "5s";
    };
    Install.WantedBy = [ "timers.target" ];
  }) folders);
}
