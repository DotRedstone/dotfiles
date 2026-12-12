# ---
# Module: S3 Cloud Mount
# Description: Declarative rclone FUSE mount for self-hosted S3 gateway with SOPS credentials
# Scope: Home Manager
# Notes:
# - S3 凭据保存在 secrets/s3-mount.yaml，由 sops-nix 在内存 tmpfs 中渲染临时 rclone 配置，
#   不向 Nix store 或 Git 写入明文密钥。
# - 服务挂载到 ~/Cloud，Dolphin 侧边栏在 home/dot/dolphin/settings.nix 中引用同一路径。
# - OpenList 在内存中组装分片，回写按文件串行以限制服务端内存峰值。
# ---

{ config, pkgs, ... }:
let
  mountPoint = "${config.home.homeDirectory}/Cloud";
  rcloneConf = config.sops.templates."rclone-s3.conf".path;
  mountScript = pkgs.writeShellScript "rclone-s3-mount-start" ''
    set -eu
    # 先卸载可能残留的失效 FUSE 挂载（ENOTCONN），否则 mkdir -p 会因 stat 失败提前退出。
    /run/wrappers/bin/fusermount3 -uz "${mountPoint}" 2>/dev/null || true
    mkdir -p "${mountPoint}"
    exec ${pkgs.rclone}/bin/rclone mount gd-s3:gd "${mountPoint}" \
      --config "${rcloneConf}" \
      --vfs-cache-mode full \
      --vfs-cache-max-size 10G \
      --vfs-cache-max-age 24h \
      --vfs-read-ahead 64M \
      --vfs-write-back 5s \
      --transfers 1 \
      --dir-cache-time 5m \
      --poll-interval 0 \
      --volname "云盘"
  '';
in
{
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
      upload_concurrency = 2
      no_check_bucket = true
      list_version = 2
    '';
  };

  systemd.user.services.rclone-s3-mount = {
    Unit = {
      Description = "Mount self-hosted S3 cloud storage at ~/Cloud";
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
      # 启动时会检查待回写文件的远端状态，避免恢复途中被默认超时打断。
      TimeoutStartSec = "5min";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
