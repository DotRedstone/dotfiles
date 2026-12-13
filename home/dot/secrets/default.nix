# ---
# Module: Secrets (Vault)
# Description: Redstone-grade encryption management
# Scope: Home Manager
# ---

{ inputs, config, pkgs, ... }: {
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

      # Google Drive Cloud Mount
      "gdrive_client_id" = {
        sopsFile = ../../../secrets/gdrive-mount.yaml;
      };
      "gdrive_client_secret" = {
        sopsFile = ../../../secrets/gdrive-mount.yaml;
      };
      "gdrive_refresh_token" = {
        sopsFile = ../../../secrets/gdrive-mount.yaml;
      };
      "gdrive_root_folder_id" = {
        sopsFile = ../../../secrets/gdrive-mount.yaml;
      };

      # VPS Info
      "vps/beacon" = {};
      "vps/conduit" = {};
      "vps/hopper" = {};
      "vps/repeater" = {};
    };
  };
}
