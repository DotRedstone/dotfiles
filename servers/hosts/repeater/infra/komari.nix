# ---
# Module: Repeater Komari
# Description: Run the pinned Komari server, local agent, and daily SQLite backup on repeater
# Scope: Host
# Notes:
# - Mutable data lives in /var/lib/komari/data and never enters the Nix store.
# ---

{ config, pkgs, ... }:
let
  komari = pkgs.callPackage ../../../packages/komari-server.nix { };
  komari-agent = pkgs.callPackage ../../../packages/komari-agent.nix { };
in
{
  users = {
    groups.komari.gid = 991;
    users.komari = {
      uid = 991;
      group = "komari";
      isSystemUser = true;
    };
  };

  systemd.tmpfiles.rules = [
    "d /var/backup/komari 0750 komari komari -"
  ];

  sops.secrets."komari/KOMARI_TOKEN".restartUnits = [ "komari-agent.service" ];

  sops.templates."repeater-komari-agent.env" = {
    owner = "root";
    group = "root";
    mode = "0400";
    content = ''
      KOMARI_TOKEN=${config.sops.placeholder."komari/KOMARI_TOKEN"}
    '';
  };

  systemd = {
    services = {
      komari-server = {
        description = "Komari monitoring server";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        wantedBy = [ "multi-user.target" ];
        environment = {
          GIN_MODE = "release";
          KOMARI_DB_FILE = "/var/lib/komari/data/komari.db";
          KOMARI_DB_TYPE = "sqlite";
          KOMARI_LISTEN = "127.0.0.1:25774";
        };
        serviceConfig = {
          Type = "simple";
          User = "komari";
          Group = "komari";
          StateDirectory = "komari";
          StateDirectoryMode = "0750";
          WorkingDirectory = "/var/lib/komari";
          ExecStart = "${komari}/bin/komari server";
          Restart = "on-failure";
          RestartSec = "5s";
          CapabilityBoundingSet = [ "" ];
          LockPersonality = true;
          NoNewPrivileges = true;
          PrivateDevices = true;
          PrivateTmp = true;
          ProtectClock = true;
          ProtectControlGroups = true;
          ProtectHome = true;
          ProtectHostname = true;
          ProtectKernelLogs = true;
          ProtectKernelModules = true;
          ProtectKernelTunables = true;
          ProtectSystem = "strict";
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
            "AF_UNIX"
          ];
          RestrictNamespaces = true;
          RestrictRealtime = true;
          RestrictSUIDSGID = true;
          UMask = "0027";
        };
      };

      komari-agent = {
        description = "Komari monitoring agent";
        after = [
          "komari-server.service"
          "network-online.target"
        ];
        wants = [
          "komari-server.service"
          "network-online.target"
        ];
        wantedBy = [ "multi-user.target" ];
        serviceConfig = {
          Type = "simple";
          EnvironmentFile = config.sops.templates."repeater-komari-agent.env".path;
          ExecStart = "${komari-agent}/bin/komari-agent -e http://127.0.0.1:25774 -t \${KOMARI_TOKEN} --disable-auto-update --disable-web-ssh";
          Restart = "on-failure";
          RestartSec = "5s";
          NoNewPrivileges = true;
          ProtectHome = true;
          ProtectSystem = "strict";
        };
      };

      komari-backup = {
        description = "Back up the Komari SQLite database";
        after = [ "komari-server.service" ];
        path = [
          pkgs.coreutils
          pkgs.sqlite
        ];
        script = ''
          backup_name="komari-$(date --utc +%Y%m%dT%H%M%SZ).db"
          sqlite3 /var/lib/komari/data/komari.db ".backup '/var/backup/komari/$backup_name'"
          find /var/backup/komari -type f -name 'komari-*.db' -mtime +30 -delete
        '';
        serviceConfig = {
          Type = "oneshot";
          User = "komari";
          Group = "komari";
          UMask = "0077";
        };
      };
    };

    timers.komari-backup = {
      description = "Daily Komari database backup";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*-*-* 03:20:00";
        Persistent = true;
        RandomizedDelaySec = "10m";
      };
    };
  };
}
