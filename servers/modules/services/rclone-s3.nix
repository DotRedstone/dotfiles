# ---
# Module: Rclone S3 Gateway
# Description: 通过回环 S3 接口提供具备磁盘缓存和异步回写的存储网关
# Scope: System
# Notes:
# - S3 返回成功时数据可能仍在本地，停机或清理缓存前须检查 VFS 回写队列。
# - RC 具有管理权限，随机密码仅保存在服务运行目录，禁止反向代理。
# ---

{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dot.services.rcloneS3;
in
{
  options.dot.services.rcloneS3 = {
    enable = lib.mkEnableOption "rclone S3 网关";
    package = lib.mkPackageOption pkgs "rclone" { };
    port = lib.mkOption {
      type = lib.types.port;
      default = 5248;
    };
    rcPort = lib.mkOption {
      type = lib.types.port;
      default = 5573;
    };
    configFile = lib.mkOption {
      type = lib.types.str;
      description = "包含 buckets 远端的运行时 rclone 配置路径。";
    };
    authFile = lib.mkOption {
      type = lib.types.str;
      description = "设置 RCLONE_AUTH_KEY 的 systemd 环境文件路径。";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    users.groups.rclone-s3 = { };
    users.users.rclone-s3 = {
      isSystemUser = true;
      group = "rclone-s3";
    };

    systemd.services.rclone-s3 = {
      description = "Rclone S3 gateway";
      after = [
        "network-online.target"
        "sops-nix.service"
      ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];

      script = ''
        set -euo pipefail
        # rclone 未指定密钥时允许匿名访问，缺少环境变量必须中止启动。
        : "''${RCLONE_AUTH_KEY:?missing S3 credentials}"
        # 允许 rclone 在 tmpfs 中刷新 OAuth 令牌。
        ${pkgs.coreutils}/bin/install -m 0600 ${lib.escapeShellArg cfg.configFile} "$RUNTIME_DIRECTORY/rclone.conf"
        read -r RCLONE_RC_PASS < /proc/sys/kernel/random/uuid
        export RCLONE_RC_PASS
        printf 'user = "admin:%s"\n' "$RCLONE_RC_PASS" > "$RUNTIME_DIRECTORY/rc.curl"

        exec ${lib.getExe cfg.package} serve s3 buckets: \
          --config "$RUNTIME_DIRECTORY/rclone.conf" \
          --addr 127.0.0.1:${toString cfg.port} \
          --rc --rc-addr 127.0.0.1:${toString cfg.rcPort} --rc-user admin \
          --cache-dir "$CACHE_DIRECTORY" \
          --vfs-cache-mode writes --vfs-write-back 5s \
          --vfs-cache-max-size 30G --vfs-cache-max-age 1h \
          --drive-chunk-size 32M --low-level-retries 10 \
          --dir-cache-time 5m --poll-interval 1m
      '';

      serviceConfig = {
        User = "rclone-s3";
        Group = "rclone-s3";
        EnvironmentFile = cfg.authFile;
        CacheDirectory = "rclone-s3";
        CacheDirectoryMode = "0700";
        RuntimeDirectory = "rclone-s3";
        RuntimeDirectoryMode = "0700";
        Restart = "on-failure";
        RestartSec = "5s";
        UMask = "0077";
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateTmp = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectSystem = "strict";
        RestrictSUIDSGID = true;
      };
    };
  };
}
