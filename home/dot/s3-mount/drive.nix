# ---
# Module: Direct Google Drive Mount
# Description: 使用本机 OAuth、独立 VFS 缓存和用户私有的 RC 套接字
# Scope: Home Manager
# ---

{
  config,
  lib,
  pkgs,
  ...
}:
let
  mount = pkgs.writeShellApplication {
    name = "warden-drive-mount";
    runtimeInputs = [
      pkgs.util-linux
      pkgs.coreutils
    ];
    text = ''
      dest="$HOME/Cloud"
      conf="$XDG_RUNTIME_DIR/rclone-monitor/drive.conf"
      if mountpoint -q "$dest"; then
        echo "云盘挂载点已被占用。" >&2
        exit 1
      fi
      mkdir -p "$dest"
      install -m 0600 "${config.sops.templates."rclone-gdrive.conf".path}" "$conf"
      exec ${pkgs.rclone}/bin/rclone mount warden-drive: "$dest" \
        --config "$conf" --cache-dir "$HOME/.cache/warden-drive" \
        --vfs-cache-mode full --vfs-cache-max-size 10G --vfs-cache-max-age 24h \
        --vfs-read-chunk-size 8M --vfs-read-chunk-size-limit 128M \
        --vfs-read-ahead 16M --vfs-write-back 5s \
        --drive-chunk-size 16M --transfers 2 --tpslimit 6 --tpslimit-burst 6 \
        --dir-cache-time 30m --poll-interval 1m --contimeout 15s \
        --rc --rc-no-auth --rc-addr "unix://$XDG_RUNTIME_DIR/rclone-monitor/rc.sock" \
        --volname "Google Drive"
    '';
  };
in
{
  config = lib.mkIf (config.warden.cloud.backend == "drive") {
    home.packages = [ pkgs.rclone ];
    sops.templates."rclone-gdrive.conf" = {
      mode = "0400";
      content = ''
        [warden-drive]
        type = drive
        scope = drive
        client_id = ${config.sops.placeholder.gdrive_client_id}
        client_secret = ${config.sops.placeholder.gdrive_client_secret}
        root_folder_id = ${config.sops.placeholder.gdrive_root_folder_id}
        # rclone 需要非空 access_token 与过去时间 expiry 以在启动时自动用 refresh_token 换取新令牌。
        token = {"access_token":"expired","token_type":"Bearer","refresh_token":"${config.sops.placeholder.gdrive_refresh_token}","expiry":"2020-01-01T00:00:00Z"}
      '';
    };

    systemd.user.services.rclone-drive-mount = {
      Unit = {
        Description = "Google Drive at ~/Cloud";
        # 运行期副本独立于密钥刷新，避免常规切换配置时中断文件传输。
        After = [
          "network-online.target"
          "sops-nix.service"
        ];
        Wants = [
          "network-online.target"
          "sops-nix.service"
        ];
      };
      Service = {
        Type = "notify";
        Environment = [ "PATH=/run/wrappers/bin:${pkgs.fuse3}/bin:/run/current-system/sw/bin" ];
        RuntimeDirectory = "rclone-monitor";
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
        ExecStart = "${mount}/bin/warden-drive-mount";
        ExecStop = "/run/wrappers/bin/fusermount3 -u %h/Cloud";
        Restart = "on-failure";
        RestartSec = "15s";
        TimeoutStartSec = "3min";
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
