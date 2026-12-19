# ---
# Module: Secrets (Vault)
# Description: Warden 的 SOPS 入口及桌面密钥映射
# Scope: Home Manager
# ---

{ inputs, config, ... }: {
  imports = [
    inputs.sops-nix.homeManagerModules.sops
  ];

  sops = {
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";

    defaultSopsFile = ../../../secrets.yaml;

    secrets = {
      # Noctalia API Keys
      "gemini_api_key" = {
        sopsFile = ../../../secrets/noctalia.yaml;
      };
      "wallhaven_api_key" = {
        sopsFile = ../../../secrets/noctalia.yaml;
      };
      "deepseek_api_key" = {
        sopsFile = ../../../secrets/noctalia.yaml;
      };

      # S3 Cloud Mount
      "s3_access_key_id" = {
        sopsFile = ../../../secrets/s3-mount.yaml;
      };
      "s3_secret_access_key" = {
        sopsFile = ../../../secrets/s3-mount.yaml;
      };

      # VPS Info
      "vps/beacon" = {};
      "vps/conduit" = {};
      "vps/hopper" = {};
      "vps/repeater" = {};
    };
  };
}
