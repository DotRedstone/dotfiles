# ---
# Module: Cloud Mount (Hopper rclone SFTP)
# Description: Mount Hopper's rclone serve sftp (Google Drive) at ~/Cloud via SSH tunnel
# Scope: Home Manager
# Notes:
# - 通过 hopper-rclone-sftp-tunnel.service 建立独立 SSH 端口转发（127.0.0.1:2022），
#   由 rclone-s3-mount.service（保留原 unit 名便于无缝切换）挂载到 ~/Cloud。
# - SFTP 原生透传 statvfs，KDE Solid 会自动将 ~/Cloud 识别为远程存储设备并显示 Google Drive 真实容量条。
# - 原 secrets/s3-mount.yaml 仍保留，如需回退到 OpenList S3 可随时切回。
# ---

{ config, pkgs, ... }:
let
  mountPoint = "${config.home.homeDirectory}/Cloud";
  s3MountPoint = "${config.home.homeDirectory}/Cloud-S3";
  s3Conf = config.sops.templates."rclone-s3.conf".path;
  sshKeyFile = "${config.home.homeDirectory}/.ssh/id_ed25519";
  sftpPort = "2022";

  knownHostsFile = pkgs.writeText "hopper-rclone-sftp-known-hosts" ''
    [127.0.0.1]:${sftpPort} ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO8lWh/xELF977F4SMvt2mOoju5dGiDWVhJFS2YEL3Qp rclone-sftp@hopper
  '';

  rcloneConf = pkgs.writeText "rclone-hopper-sftp.conf" ''
    [gd-sftp]
    type = sftp
    host = 127.0.0.1
    port = ${sftpPort}
    user = dot
    key_file = ${sshKeyFile}
    known_hosts_file = ${knownHostsFile}
    shell_type = none
    md5sum_command = none
    sha1sum_command = none
    chunk_size = 255k
    concurrency = 64
  '';

  mountScript = pkgs.writeShellScript "rclone-s3-mount-start" ''
    set -eu
    # 等待本地 SSH 隧道端口就绪，避免开机/重连时竞态失败。
    for _ in $(seq 1 30); do
      if ${pkgs.bash}/bin/bash -c "exec 3<>/dev/tcp/127.0.0.1/${sftpPort}" 2>/dev/null; then
        break
      fi
      sleep 1
    done

    # 先卸载可能残留的失效 FUSE 挂载（ENOTCONN），否则 mkdir -p 会因 stat 失败提前退出。
    /run/wrappers/bin/fusermount3 -uz "${mountPoint}" 2>/dev/null || true
    mkdir -p "${mountPoint}"

    exec ${pkgs.rclone}/bin/rclone mount gd-sftp: "${mountPoint}" \
      --config "${rcloneConf}" \
      --vfs-cache-mode full \
      --vfs-cache-max-size 10G \
      --vfs-cache-max-age 24h \
      --vfs-read-chunk-size 16M \
      --vfs-read-chunk-size-limit 256M \
      --vfs-read-chunk-streams 8 \
      --vfs-read-ahead 128M \
      --vfs-write-back 5s \
      --multi-thread-streams 8 \
      --multi-thread-cutoff 16M \
      --multi-thread-chunk-size 8M \
      --dir-cache-time 5m \
      --poll-interval 0 \
      --volname "云盘"
  '';

  s3MountScript = pkgs.writeShellScript "rclone-s3-cf-mount-start" ''
    set -eu
    # 先卸载可能残留的失效 FUSE 挂载（ENOTCONN），否则 mkdir -p 会因 stat 失败提前退出。
    /run/wrappers/bin/fusermount3 -uz "${s3MountPoint}" 2>/dev/null || true
    mkdir -p "${s3MountPoint}"

    exec ${pkgs.rclone}/bin/rclone mount gd-s3:gd "${s3MountPoint}" \
      --config "${s3Conf}" \
      --vfs-cache-mode full \
      --vfs-cache-max-size 10G \
      --vfs-cache-max-age 24h \
      --vfs-read-chunk-size 16M \
      --vfs-read-chunk-size-limit 256M \
      --vfs-read-chunk-streams 8 \
      --vfs-read-ahead 128M \
      --vfs-write-back 5s \
      --multi-thread-streams 8 \
      --multi-thread-cutoff 16M \
      --multi-thread-chunk-size 8M \
      --transfers 2 \
      --dir-cache-time 5m \
      --poll-interval 0 \
      --volname "云盘-S3"
  '';
in
{
  home.packages = [
    pkgs.rclone
  ];

  systemd.user.services.hopper-rclone-sftp-tunnel = {
    Unit = {
      Description = "SSH local port forward to Hopper rclone-sftp (127.0.0.1:${sftpPort})";
      After = [
        "network-online.target"
        "sops-nix.service"
      ];
      Wants = [ "network-online.target" ];
      Requires = [ "sops-nix.service" ];
    };

    Service = {
      ExecStart = "${pkgs.openssh}/bin/ssh -N -T -o BatchMode=yes -o ExitOnForwardFailure=yes -o ControlMaster=no -o Compression=no -c aes128-gcm@openssh.com -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -L 127.0.0.1:${sftpPort}:127.0.0.1:${sftpPort} hopper";
      Restart = "always";
      RestartSec = "3s";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };

  systemd.user.services.rclone-s3-mount = {
    Unit = {
      Description = "Mount Hopper Google Drive (rclone-sftp) at ~/Cloud";
      After = [
        "network-online.target"
        "hopper-rclone-sftp-tunnel.service"
      ];
      Wants = [
        "network-online.target"
        "hopper-rclone-sftp-tunnel.service"
      ];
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
      TimeoutStartSec = "2min";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };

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

  systemd.user.services.rclone-s3-cf-mount = {
    Unit = {
      Description = "Mount self-hosted S3 cloud storage (CF) at ~/Cloud-S3";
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
      ExecStart = "${s3MountScript}";
      ExecStop = "/run/wrappers/bin/fusermount3 -u ${s3MountPoint}";
      Restart = "on-failure";
      RestartSec = "5s";
      TimeoutStartSec = "5min";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
