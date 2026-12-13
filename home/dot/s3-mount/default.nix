# ---
# Module: S3 Cloud Mount
# Description: Declarative rclone FUSE mount for self-hosted S3 gateway (s3.bdot.in) with SOPS credentials
# Scope: Home Manager
# Notes:
# - S3 凭据保存在 secrets/s3-mount.yaml，由 sops-nix 在内存 tmpfs 中渲染临时 rclone 配置，
#   不向 Nix store 或 Git 写入明文密钥。
# - 服务挂载到 ~/Cloud，由 KDE Solid 自动在 Dolphin 左侧「远程位置」栏显示。
# - OpenList S3 网关经 Cloudflare NRT 双向优选直连，HTTP/1.1 多 TCP 并发配合 8M 分块。
# ---

{ config, pkgs, ... }:
let
  mountPoint = "${config.home.homeDirectory}/Cloud";
  s3Conf = config.sops.templates."rclone-s3.conf".path;

  mountScript = pkgs.writeShellScript "rclone-s3-mount-start" ''
    set -eu
    # 先卸载可能残留的失效 FUSE 挂载（ENOTCONN），否则 mkdir -p 会因 stat 失败提前退出。
    /run/wrappers/bin/fusermount3 -uz "${mountPoint}" 2>/dev/null || true
    mkdir -p "${mountPoint}"

    exec ${pkgs.rclone}/bin/rclone mount gd-s3:gd "${mountPoint}" \
      --config "${s3Conf}" \
      --vfs-cache-mode full \
      --vfs-cache-max-size 10G \
      --vfs-cache-max-age 24h \
      --vfs-read-chunk-size 8M \
      --vfs-read-chunk-size-limit 256M \
      --vfs-read-chunk-streams 8 \
      --vfs-read-ahead 32M \
      --vfs-write-back 5s \
      --multi-thread-streams 8 \
      --multi-thread-cutoff 16M \
      --multi-thread-chunk-size 8M \
      --transfers 2 \
      --dir-cache-time 5m \
      --poll-interval 0 \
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

  sops.templates."rclone-s3.conf" = {
    mode = "0400";
    content = ''
      [gd-s3]
      type = s3
      provider = Other
      access_key_id = ${config.sops.placeholder.s3_access_key_id}
      secret_access_key = ${config.sops.placeholder.s3_secret_access_key}
      region = us-east-1
      endpoint = https://s3.bdot.in
      force_path_style = true
      sign_accept_encoding = false
      disable_http2 = true
      chunk_size = 16M
      upload_cutoff = 16M
      upload_concurrency = 4
      no_check_bucket = true
      list_version = 2
    '';
  };

  systemd.user.services.rclone-s3-mount = {
    Unit = {
      Description = "Mount self-hosted S3 cloud storage (s3.bdot.in) at ~/Cloud";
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
