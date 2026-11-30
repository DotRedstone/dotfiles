# ---
# Module: Repeater RustDesk Server
# Description: Run hbbs/hbbr reachable only through the EasyTier mesh interface
# Scope: Host
# Notes:
# - hbbs/hbbr cannot bind a specific address; isolation comes from the firewall
#   only permitting the mesh interface (tun0). No public port is opened.
# - The 5M uplink is the relay bottleneck; --mask plus a relay hint keeps mesh
#   peers on direct connections and uses the relay only as fallback.
# - Runtime state (SQLite, keypair, peer records) lives in /var/lib/rustdesk.
# ---

{ config, lib, pkgs, ... }:

let
  stateDir = "/var/lib/rustdesk";
  meshAddr = "10.8.0.2";
  meshCidr = "10.8.0.0/24";
in
{
  users = {
    groups.rustdesk = { };
    users.rustdesk = {
      group = "rustdesk";
      isSystemUser = true;
      home = stateDir;
      createHome = false;
    };
  };

  systemd.tmpfiles.rules = [
    "d ${stateDir} 0700 rustdesk rustdesk -"
  ];

  # 仅对 mesh 网卡放行；公网侧不开放任何 RustDesk 端口。
  networking.firewall.interfaces.tun0.allowedTCPPorts = [
    21115
    21116
    21117
    21118
  ];
  networking.firewall.interfaces.tun0.allowedUDPPorts = [
    21116
  ];

  systemd.services.rustdesk-hbbs = {
    description = "RustDesk ID/Rendezvous Server (EasyTier mesh only)";
    after = [ "network.target" "easytier-repeater.service" ];
    requires = [ "easytier-repeater.service" ];
    wantedBy = [ "multi-user.target" ];
    environment = {
      HOME = stateDir;
      RUST_LOG = "info";
    };
    serviceConfig = {
      Type = "simple";
      User = "rustdesk";
      Group = "rustdesk";
      WorkingDirectory = stateDir;
      # -r 告知客户端 relay 地址（走 mesh）；--mask 让 mesh 对端按 LAN 直连处理。
      ExecStart = "${pkgs.rustdesk-server}/bin/hbbs -p 21116 -r ${meshAddr}:21117 --mask ${meshCidr}";
      Restart = "on-failure";
      RestartSec = "5s";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      ReadWritePaths = [ stateDir ];
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
      LimitNOFILE = 4096;
    };
  };

  systemd.services.rustdesk-hbbr = {
    description = "RustDesk Relay Server (EasyTier mesh only)";
    after = [ "network.target" "easytier-repeater.service" ];
    requires = [ "easytier-repeater.service" ];
    wantedBy = [ "multi-user.target" ];
    environment = {
      HOME = stateDir;
      RUST_LOG = "info";
    };
    serviceConfig = {
      Type = "simple";
      User = "rustdesk";
      Group = "rustdesk";
      WorkingDirectory = stateDir;
      ExecStart = "${pkgs.rustdesk-server}/bin/hbbr -p 21117";
      Restart = "on-failure";
      RestartSec = "5s";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      ReadWritePaths = [ stateDir ];
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" ];
      LimitNOFILE = 4096;
    };
  };
}