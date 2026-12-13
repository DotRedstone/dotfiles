# ---
# Module: Cloud Drive Mount
# Description: Declarative rclone FUSE mount for native Google Drive with SOPS credentials
# Scope: Home Manager
# Notes:
# - Google Drive OAuth 凭据保存在 secrets/gdrive-mount.yaml，由 sops-nix 渲染至 tmpfs，
#   启动时复制到 $XDG_RUNTIME_DIR 供 rclone 在内存中刷新短期 access_token，不写入磁盘或 Nix store。
# - 服务挂载到 ~/Cloud，由 KDE Solid 自动在 Dolphin 左侧「远程位置」栏显示，并原生上报真实 10 TiB 容量。
# - 开启仅监听回环 127.0.0.1:5572 的 RC API，供同目录 progress-notifier.nix 推送桌面上传进度条通知。
# ---

{ config, pkgs, ... }:
let
  mountPoint = "${config.home.homeDirectory}/Cloud";
  gdriveTemplate = config.sops.templates."rclone-gdrive.conf".path;

  mountScript = pkgs.writeShellScript "rclone-s3-mount-start" ''
    set -eu
    # 先卸载可能残留的失效 FUSE 挂载（ENOTCONN），否则 mkdir -p 会因 stat 失败提前退出。
    /run/wrappers/bin/fusermount3 -uz "${mountPoint}" 2>/dev/null || true
    mkdir -p "${mountPoint}"

    runtimeDir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    runtimeConf="''${runtimeDir}/rclone-gdrive.conf"
    ${pkgs.coreutils}/bin/install -m 0600 "${gdriveTemplate}" "''${runtimeConf}"

    exec ${pkgs.rclone}/bin/rclone mount gd: "${mountPoint}" \
      --config "''${runtimeConf}" \
      --vfs-cache-mode full \
      --vfs-cache-max-size 10G \
      --vfs-cache-max-age 24h \
      --vfs-read-chunk-size 8M \
      --vfs-read-chunk-size-limit 256M \
      --vfs-read-chunk-streams 8 \
      --vfs-read-ahead 32M \
      --vfs-write-back 5s \
      --drive-chunk-size 16M \
      --timeout 45s \
      --contimeout 15s \
      --low-level-retries 10 \
      --multi-thread-streams 8 \
      --multi-thread-cutoff 16M \
      --multi-thread-chunk-size 8M \
      --transfers 4 \
      --dir-cache-time 5m \
      --poll-interval 1m \
      --rc \
      --rc-addr 127.0.0.1:5572 \
      --rc-no-auth \
      --volname "云盘"
  '';
in
{
  imports = [
    ./progress-notifier.nix
  ];

  home.packages = [
    pkgs.rclone
  ];

  sops.templates."rclone-gdrive.conf" = {
    mode = "0400";
    content = ''
      [gd]
      type = drive
      scope = drive
      client_id = ${config.sops.placeholder.gdrive_client_id}
      client_secret = ${config.sops.placeholder.gdrive_client_secret}
      root_folder_id = ${config.sops.placeholder.gdrive_root_folder_id}
      # rclone 需要非空 access_token 与过去时间 expiry 以在启动时自动用 refresh_token 换取新令牌。
      token = {"access_token":"expired","token_type":"Bearer","refresh_token":"${config.sops.placeholder.gdrive_refresh_token}","expiry":"2020-01-01T00:00:00Z"}
      chunk_size = 16M
    '';
  };

  systemd.user.services.rclone-s3-mount = {
    Unit = {
      Description = "Mount Google Drive natively at ~/Cloud";
      After = [
        "network-online.target"
        "sops-nix.service"
      ];
      Wants = [ "network-online.target" ];
      Requires = [ "sops-nix.service" ];
    };

    Service = {
      Type = "notify";
      Environment = [
        "PATH=/run/wrappers/bin:${pkgs.fuse3}/bin:/run/current-system/sw/bin"
      ];
      ExecStart = "${mountScript}";
      ExecStop = "/run/wrappers/bin/fusermount3 -u ${mountPoint}";
      Restart = "on-failure";
      RestartSec = "5s";
      TimeoutStartSec = "5min";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
