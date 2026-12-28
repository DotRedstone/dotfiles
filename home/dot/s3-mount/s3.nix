# ---
# Module: S3 Cloud Mount
# Description: Declarative rclone FUSE mount for self-hosted S3 gateway (s3.bdot.in) with SOPS credentials
# Scope: Home Manager
# Notes:
# - S3 凭据保存在 secrets/s3-mount.yaml，由 sops-nix 在内存 tmpfs 中渲染临时 rclone 配置，
#   不向 Nix store 或 Git 写入明文密钥。
# - 服务挂载到 ~/Cloud，经 Cloudflare 优选直连 Hopper 的 rclone 1.76 异步落盘 S3 网关（不直连源站 IP、不走代理）。
# - 开启仅监听回环 127.0.0.1:5572 的 RC API，供 progress-notifier.nix 与 DMS 2 Rclone Monitor 插件实时展示进度。
# ---

{
  config,
  lib,
  pkgs,
  ...
}:
let
  mountPoint = "${config.home.homeDirectory}/Cloud";
  s3Conf = config.sops.templates."rclone-s3.conf".path;

  mountScript = pkgs.writeShellScript "rclone-s3-mount-start" ''
    set -eu
    # 强制清除代理环境变量，确保直连 Cloudflare 优选入口 s3.bdot.in。
    unset HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy

    if ${pkgs.util-linux}/bin/mountpoint -q "${mountPoint}"; then exit 1; fi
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
      --vfs-disk-space-total-size 10T \
      --multi-thread-streams 8 \
      --multi-thread-cutoff 16M \
      --multi-thread-chunk-size 8M \
      --transfers 4 \
      --timeout 45s \
      --contimeout 15s \
      --low-level-retries 10 \
      --dir-cache-time 5m \
      --poll-interval 0 \
      --rc \
      --rc-addr 127.0.0.1:5572 \
      --rc-no-auth \
      --volname "云盘"
  '';
in
{
  config = lib.mkIf (config.warden.cloud.backend == "s3") {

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
  };
}
