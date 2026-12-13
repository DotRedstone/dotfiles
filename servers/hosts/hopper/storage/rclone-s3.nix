# ---
# Module: Hopper Rclone S3 Gateway
# Description: 将现有 Google Drive 根目录映射为 gd 桶
# Scope: Host
# Notes:
# - 沿用 rclone_sftp 下的 OAuth 密钥，避免在 SOPS 内重复保存。
# ---

{ config, ... }:

let
  inherit (config.sops) placeholder templates;
  restartUnits = [ "rclone-s3.service" ];
in
{
  dot.services.rcloneS3 = {
    enable = true;
    configFile = templates."rclone-s3.conf".path;
    authFile = templates."rclone-s3.env".path;
  };

  sops.secrets = {
    "rclone_sftp/client_id" = { };
    "rclone_sftp/client_secret" = { };
    "rclone_sftp/refresh_token" = { };
    "rclone_sftp/root_folder_id" = { };
    "rclone_s3/access_key_id" = { };
    "rclone_s3/secret_access_key" = { };
  };

  sops.templates."rclone-s3.env" = {
    inherit restartUnits;
    mode = "0400";
    # systemd 去掉外层单引号，保留 rclone CSV 单字段所需的双引号。
    content = ''
      RCLONE_AUTH_KEY='"${placeholder."rclone_s3/access_key_id"},${
        placeholder."rclone_s3/secret_access_key"
      }"'
    '';
  };

  sops.templates."rclone-s3.conf" = {
    inherit restartUnits;
    owner = "rclone-s3";
    mode = "0400";
    content = ''
      [gd]
      type = drive
      scope = drive
      client_id = ${placeholder."rclone_sftp/client_id"}
      client_secret = ${placeholder."rclone_sftp/client_secret"}
      root_folder_id = ${placeholder."rclone_sftp/root_folder_id"}
      # 用过期占位令牌触发首次刷新。
      token = {"access_token":"expired","token_type":"Bearer","refresh_token":"${
        placeholder."rclone_sftp/refresh_token"
      }","expiry":"2020-01-01T00:00:00Z"}

      [buckets]
      type = combine
      upstreams = gd=gd:
    '';
  };
}
