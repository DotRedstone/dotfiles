# ---
# Module: Repeater Hydro OJ
# Description: Run MongoDB, go-judge sandbox, and Hydro OJ backend on repeater
# Scope: Host
# Notes:
# - Application source and prebuilt UI assets live in /var/lib/hydro/app.
# - MongoDB WiredTiger cache is capped at 0.25 GB for the 1.8 GiB host.
# ---

{ lib, pkgs, ... }:
let
  stateDir = "/var/lib/hydro";
  appDir = "${stateDir}/app";

  judgeEnv = pkgs.buildEnv {
    name = "hydro-judge-env";
    paths = with pkgs; [
      bashInteractive
      coreutils
      diffutils
      findutils
      gawk
      gcc
      gnugrep
      gnused
      python3
      unzip
    ];
  };

  yamlFormat = pkgs.formats.yaml { };

  mountEntry = source: target: {
    type = "bind";
    inherit source target;
    readonly = true;
  };

  mountConf = yamlFormat.generate "hydro-mount.yaml" {
    mount = [
      (mountEntry "${judgeEnv}/bin" "/bin")
      (mountEntry "${judgeEnv}/bin" "/usr/bin")
      (mountEntry "${judgeEnv}/lib" "/lib")
      (mountEntry "${judgeEnv}/share" "/share")
      (mountEntry "${judgeEnv}/etc" "/etc")
      (mountEntry "/nix/store" "/nix/store")
      {
        type = "bind";
        source = "/dev/null";
        target = "/dev/null";
      }
      {
        type = "bind";
        source = "/dev/urandom";
        target = "/dev/urandom";
      }
      {
        type = "tmpfs";
        target = "/w";
        data = "size=256m,nr_inodes=8k";
      }
      {
        type = "tmpfs";
        target = "/tmp";
        data = "size=256m,nr_inodes=8k";
      }
    ];
    proc = true;
    workDir = "/w";
    hostName = "executor_server";
    domainName = "executor_server";
    uid = 1536;
    gid = 1536;
  };
in
{
  nixpkgs.config.allowUnfreePredicate = package: lib.getName package == "mongodb-ce";

  services.mongodb = {
    enable = true;
    package = pkgs.mongodb-ce;
    mongoshPackage = pkgs.mongosh;
    bind_ip = "127.0.0.1";
    extraConfig = ''
      storage:
        wiredTiger:
          engineConfig:
            cacheSizeGB: 0.25
    '';
  };

  users = {
    groups.hydro = { };
    users.hydro = {
      group = "hydro";
      isSystemUser = true;
      home = stateDir;
      createHome = true;
    };
  };

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0750 hydro hydro -"
    "d ${appDir} 0755 hydro hydro -"
    "d ${stateDir}/static 0750 hydro hydro -"
    "d ${stateDir}/.hydro 0750 hydro hydro -"
  ];

  systemd.services = {
    go-judge = {
      description = "go-judge sandbox for Hydro OJ";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "simple";
        ExecStart = "${pkgs.go-judge}/bin/go-judge -mount-conf ${mountConf} -http-addr=127.0.0.1:5050";
        LimitSTACK = "infinity";
        Restart = "always";
        RestartSec = "5s";
      };
    };

    hydro = {
      description = "Hydro OJ web and judge coordinator";
      after = [
        "network-online.target"
        "mongodb.service"
        "go-judge.service"
      ];
      wants = [
        "network-online.target"
        "mongodb.service"
        "go-judge.service"
      ];
      wantedBy = [ "multi-user.target" ];
      path = [
        pkgs.coreutils
        pkgs.nodejs
      ];
      environment = {
        HOME = stateDir;
        DEFAULT_STORE_PATH = "${stateDir}/static";
        NODE_ENV = "production";
      };
      serviceConfig = {
        Type = "simple";
        User = "hydro";
        Group = "hydro";
        WorkingDirectory = appDir;
        ExecStartPre = pkgs.writeShellScript "hydro-init" ''
          set -euo pipefail
          mkdir -p "${stateDir}/.hydro" "${stateDir}/static"
          if [ ! -f "${stateDir}/.hydro/addon.json" ]; then
            printf '[\n  "@hydrooj/ui-default",\n  "@hydrooj/hydrojudge",\n  "@hydrooj/fps-importer"\n]\n' > "${stateDir}/.hydro/addon.json"
          fi
          if [ ! -f "${stateDir}/.hydro/config.json" ]; then
            printf '{\n  "uri": "mongodb://127.0.0.1:27017/hydro"\n}\n' > "${stateDir}/.hydro/config.json"
          fi
        '';
        ExecStart = "${pkgs.nodejs}/bin/node -r @hydrooj/register packages/hydrooj/bin/hydrooj";
        Restart = "always";
        RestartSec = "5s";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ReadWritePaths = [ stateDir ];
        PrivateTmp = true;
      };
    };
  };
}
