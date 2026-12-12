# ---
# Module: Rclone SFTP Gateway
# Description: Loopback-bound rclone serve sftp gateway for Google Drive with SOPS credentials and SSH key auth
# Scope: System
# Notes:
# - Google Drive OAuth credentials are rendered from SOPS into tmpfs and copied into RuntimeDirectory
#   so rclone can refresh access tokens without writing to persistent disk or the Nix store.
# - Keep listenAddress bound to loopback or a trusted private interface; do not expose SFTP on 0.0.0.0.
# ---

{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dot.services.rcloneSftp;

  authorizedKeysFile = pkgs.writeText "rclone-sftp-authorized-keys" (
    lib.concatStringsSep "\n" cfg.authorizedKeys + "\n"
  );

  startScript = pkgs.writeShellScript "rclone-sftp-start" ''
    set -euo pipefail

    host_key="/var/lib/rclone-sftp/ssh_host_ed25519_key"
    runtime_conf="/run/rclone-sftp/rclone.conf"

    if [ ! -f "$host_key" ]; then
      ${pkgs.openssh}/bin/ssh-keygen -q -t ed25519 -N "" -f "$host_key" -C "rclone-sftp@${config.networking.hostName}"
    fi

    ${pkgs.coreutils}/bin/install -m 0600 "${config.sops.templates."rclone-sftp.conf".path}" "$runtime_conf"

    exec ${lib.getExe pkgs.rclone} serve sftp "${cfg.remoteName}:" \
      --config "$runtime_conf" \
      --addr "${cfg.listenAddress}" \
      --authorized-keys "${authorizedKeysFile}" \
      --key "$host_key" \
      --cache-dir /var/cache/rclone-sftp \
      --vfs-cache-mode "${cfg.vfsCacheMode}" \
      --vfs-cache-max-size "${cfg.vfsCacheMaxSize}" \
      --vfs-cache-max-age "${cfg.vfsCacheMaxAge}" \
      --dir-cache-time "${cfg.dirCacheTime}" \
      --poll-interval "${cfg.pollInterval}" \
      --uid "${toString cfg.uid}" \
      --gid "${toString cfg.gid}"
  '';
in
{
  options.dot.services.rcloneSftp = {
    enable = lib.mkEnableOption "the rclone serve sftp Google Drive gateway";

    listenAddress = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1:2022";
      description = "Address and port for rclone serve sftp to bind.";
    };

    authorizedKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "SSH public keys authorized to authenticate with the SFTP gateway.";
    };

    remoteName = lib.mkOption {
      type = lib.types.str;
      default = "gd";
      description = "Rclone remote name exposed by serve sftp.";
    };

    driveChunkSize = lib.mkOption {
      type = lib.types.str;
      default = "64M";
      description = "Google Drive resumable upload chunk size.";
    };

    vfsCacheMode = lib.mkOption {
      type = lib.types.enum [
        "off"
        "minimal"
        "writes"
        "full"
      ];
      default = "writes";
      description = "VFS cache mode for SFTP writes and renames.";
    };

    vfsCacheMaxSize = lib.mkOption {
      type = lib.types.str;
      default = "10G";
      description = "Maximum on-disk size for the VFS cache.";
    };

    vfsCacheMaxAge = lib.mkOption {
      type = lib.types.str;
      default = "1h";
      description = "Maximum idle age of cached VFS objects.";
    };

    dirCacheTime = lib.mkOption {
      type = lib.types.str;
      default = "5m";
      description = "Directory entry cache lifetime.";
    };

    pollInterval = lib.mkOption {
      type = lib.types.str;
      default = "1m";
      description = "Google Drive change-polling interval.";
    };

    uid = lib.mkOption {
      type = lib.types.int;
      default = 1000;
      description = "UID reported for served files and directories.";
    };

    gid = lib.mkOption {
      type = lib.types.int;
      default = 100;
      description = "GID reported for served files and directories.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.authorizedKeys != [ ];
        message = "dot.services.rcloneSftp.authorizedKeys must contain at least one SSH public key.";
      }
    ];

    sops.secrets = {
      "rclone_sftp/client_id".restartUnits = [ "rclone-sftp.service" ];
      "rclone_sftp/client_secret".restartUnits = [ "rclone-sftp.service" ];
      "rclone_sftp/refresh_token".restartUnits = [ "rclone-sftp.service" ];
      "rclone_sftp/root_folder_id".restartUnits = [ "rclone-sftp.service" ];
    };

    sops.templates."rclone-sftp.conf" = {
      owner = "rclone-sftp";
      group = "rclone-sftp";
      mode = "0400";
      content = ''
        [${cfg.remoteName}]
        type = drive
        scope = drive
        client_id = ${config.sops.placeholder."rclone_sftp/client_id"}
        client_secret = ${config.sops.placeholder."rclone_sftp/client_secret"}
        root_folder_id = ${config.sops.placeholder."rclone_sftp/root_folder_id"}
        # rclone requires a non-empty access_token and non-zero past expiry to trigger automatic refresh.
        token = {"access_token":"expired","token_type":"Bearer","refresh_token":"${config.sops.placeholder."rclone_sftp/refresh_token"}","expiry":"2020-01-01T00:00:00Z"}
        chunk_size = ${cfg.driveChunkSize}
      '';
    };

    users = {
      groups.rclone-sftp = { };
      users.rclone-sftp = {
        isSystemUser = true;
        group = "rclone-sftp";
        home = "/var/lib/rclone-sftp";
      };
    };

    environment.systemPackages = [ pkgs.rclone ];

    systemd.services.rclone-sftp = {
      description = "Rclone SFTP gateway for Google Drive";
      after = [
        "network-online.target"
        "sops-nix.service"
      ];
      wants = [
        "network-online.target"
        "sops-nix.service"
      ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        Type = "simple";
        User = "rclone-sftp";
        Group = "rclone-sftp";
        StateDirectory = "rclone-sftp";
        StateDirectoryMode = "0700";
        CacheDirectory = "rclone-sftp";
        CacheDirectoryMode = "0700";
        RuntimeDirectory = "rclone-sftp";
        RuntimeDirectoryMode = "0700";
        WorkingDirectory = "/var/lib/rclone-sftp";
        ExecStart = "${startScript}";
        Restart = "on-failure";
        RestartSec = "5s";
        SuccessExitStatus = "143";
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
