# ---
# Module: S3 Cloud Mount
# Description: Declarative rclone FUSE mount for self-hosted S3 gateway with SOPS credentials
# Scope: Home Manager
# Notes:
# - S3 凭据保存在 secrets/s3-mount.yaml，由 sops-nix 在内存 tmpfs 中渲染临时 rclone 配置，
#   不向 Nix store 或 Git 写入明文密钥。
# - 服务挂载到 ~/Cloud，Dolphin 侧边栏在 home/dot/dolphin/settings.nix 中引用同一路径。
# - 本机通过 Hopper 的 SSH 转发访问 S3。OpenList 在内存中组装分片，回写按文件串行。
# ---

{ config, pkgs, ... }:
let
  mountPoint = "${config.home.homeDirectory}/Cloud";
  rcloneConf = config.sops.templates."rclone-s3.conf".path;
  tunnelAddress = "127.0.0.1:15246";
  s3Endpoint = "http://${tunnelAddress}";
  forward = "${tunnelAddress}:127.0.0.1:5246";
  tunnelScript = pkgs.writeShellScript "rclone-s3-tunnel-start" ''
    set -eu
    ssh=(${pkgs.openssh}/bin/ssh -o BatchMode=yes -o ConnectTimeout=10)
    if master=$("''${ssh[@]}" -O check hopper 2>&1); then
      # 复用已建立的连接时，只管理本挂载的端口转发。
      "''${ssh[@]}" -O forward -L "${forward}" hopper
      cancelForward() {
        if current=$("''${ssh[@]}" -O check hopper 2>&1) && [ "$current" = "$master" ]; then
          "''${ssh[@]}" -O cancel -L "${forward}" hopper || true
        fi
      }
      trap cancelForward EXIT
      trap 'exit 0' INT TERM
      while current=$("''${ssh[@]}" -O check hopper 2>&1) && [ "$current" = "$master" ]; do
        ${pkgs.coreutils}/bin/sleep 5
      done
      exit 1
    fi
    exec "''${ssh[@]}" -NT -o ExitOnForwardFailure=yes -o ControlMaster=no -o ControlPath=none \
      -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -L "${forward}" hopper
  '';
  mountScript = pkgs.writeShellScript "rclone-s3-mount-start" ''
    set -eu
    status=$(${pkgs.curl}/bin/curl --silent --show-error --retry 12 --retry-connrefused \
      --retry-delay 1 --max-time 3 --output /dev/null --write-out '%{http_code}' "${s3Endpoint}/")
    if [ "$status" != 403 ]; then
      echo "OpenList S3 returned HTTP $status during startup" >&2
      exit 1
    fi
    mkdir -p "${mountPoint}"
    /run/wrappers/bin/fusermount3 -uz "${mountPoint}" 2>/dev/null || true
    exec ${pkgs.rclone}/bin/rclone mount gd-s3: "${mountPoint}" \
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
      endpoint = ${s3Endpoint}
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

  systemd.user.services.rclone-s3-tunnel = {
    Unit = {
      Description = "Forward OpenList S3 from Hopper over SSH";
      After = [
        "network-online.target"
        "sops-nix.service"
      ];
      Wants = [ "network-online.target" ];
      Requires = [ "sops-nix.service" ];
      PartOf = [ "rclone-s3-mount.service" ];
    };

    Service = {
      ExecStart = "${tunnelScript}";
      Restart = "on-failure";
      RestartSec = "5s";
    };
  };

  systemd.user.services.rclone-s3-mount = {
    Unit = {
      Description = "Mount self-hosted S3 cloud storage at ~/Cloud";
      After = [
        "network-online.target"
        "sops-nix.service"
        "rclone-s3-tunnel.service"
      ];
      Wants = [
        "network-online.target"
        "rclone-s3-tunnel.service"
      ];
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
