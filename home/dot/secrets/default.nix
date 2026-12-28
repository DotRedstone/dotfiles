# ---
# Module: Secrets (Vault)
# Description: Warden 的 SOPS 入口及桌面密钥映射
# Scope: Home Manager
# ---

{ inputs, config, lib, ... }: {
  imports = [
    inputs.sops-nix.homeManagerModules.sops
  ];

  sops = {
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";

    defaultSopsFile = ../../../secrets.yaml;

    secrets = (if config.warden.cloud.backend == "drive" then
      lib.genAttrs [
        "gdrive_client_id"
        "gdrive_client_secret"
        "gdrive_refresh_token"
        "gdrive_root_folder_id"
      ] (_: { sopsFile = ../../../secrets/gdrive-mount.yaml; })
    else
      lib.genAttrs [ "s3_access_key_id" "s3_secret_access_key" ]
        (_: { sopsFile = ../../../secrets/s3-mount.yaml; })
    ) // {
      # DMS
      "deepseek_api_key" = {
        sopsFile = ../../../secrets/desktop.yaml;
      };

      # VPS Info
      "vps/beacon" = {};
      "vps/conduit" = {};
      "vps/hopper" = {};
      "vps/repeater" = {};
    };
  };
}
