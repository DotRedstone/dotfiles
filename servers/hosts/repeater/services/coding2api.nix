# ---
# Module: Repeater Coding2API
# Description: Run RobbsLuo/Coding2API behind loopback-only nginx on port 7866
# Scope: Host
# Notes:
# - Mutable SQLite/data lives in /var/lib/coding2api and never enters the Nix store.
# ---

{ pkgs, ... }:
let
  coding2api = pkgs.callPackage ../../../packages/coding2api.nix { };
  stateDir = "/var/lib/coding2api";
  port = 7866;
in
{
  users = {
    groups.coding2api = { };
    users.coding2api = {
      group = "coding2api";
      isSystemUser = true;
      home = stateDir;
      createHome = false;
    };
  };

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0700 coding2api coding2api -"
    "d ${stateDir}/data 0700 coding2api coding2api -"
  ];

  systemd.services.coding2api = {
    description = "Coding2API Multi-Provider Gateway and Web Panel";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    environment = {
      HOST = "127.0.0.1";
      PORT = toString port;
      DATA_DIR = "${stateDir}/data";
      ALLOWED_HOSTS = "127.0.0.1,localhost,47.110.239.66,47.110.239.66:8443,codearts.bdot.in,c2a.bdot.in";
      ADMIN_USERNAMES = "dot";
    };

    serviceConfig = {
      Type = "simple";
      User = "coding2api";
      Group = "coding2api";
      WorkingDirectory = stateDir;
      ExecStartPre = "${pkgs.coreutils}/bin/ln -sfn ${coding2api}/share/coding2api/web ${stateDir}/web";
      ExecStart =
        let
          launcher = pkgs.writeShellScript "coding2api-launcher" ''
            set -euo pipefail
            secret_file="${stateDir}/app_secret.env"
            if [ ! -f "$secret_file" ]; then
              secret="$(${pkgs.coreutils}/bin/head -c 32 /dev/urandom | ${pkgs.coreutils}/bin/od -An -tx1 | ${pkgs.coreutils}/bin/tr -d ' \n')"
              printf 'APP_SECRET=%s\n' "$secret" > "$secret_file"
              ${pkgs.coreutils}/bin/chmod 600 "$secret_file"
            fi
            set -a
            . "$secret_file"
            set +a
            exec ${coding2api}/bin/coding2api
          '';
        in
        "${launcher}";
      Restart = "always";
      RestartSec = "5s";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ReadWritePaths = [ stateDir ];
      PrivateTmp = true;
    };
  };
}
