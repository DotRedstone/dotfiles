# ---
# Module: Repeater EasyTier
# Description: Run the EasyTier 2.4.5 relay hub for the repeater mesh network
# Scope: Host
# Notes:
# - Retired target peer (81.69.253.208:11010) was removed on 2026-11-23.
# - Network credentials are decrypted at runtime via sops-nix.
# ---

{ config, pkgs, ... }:
let
  easytier = pkgs.callPackage ../../../packages/easytier-2_4_5.nix { };
in
{
  sops.secrets = {
    "easytier/ET_NETWORK_SECRET".restartUnits = [ "easytier-repeater.service" ];
    "easytier/ET_MULTI_THREAD".restartUnits = [ "easytier-repeater.service" ];
    "easytier/ET_BIND_DEVICE".restartUnits = [ "easytier-repeater.service" ];
  };

  sops.templates."repeater-easytier.env" = {
    owner = "root";
    group = "root";
    mode = "0400";
    content = ''
      ET_NETWORK_SECRET=${config.sops.placeholder."easytier/ET_NETWORK_SECRET"}
      ET_MULTI_THREAD=${config.sops.placeholder."easytier/ET_MULTI_THREAD"}
      ET_BIND_DEVICE=${config.sops.placeholder."easytier/ET_BIND_DEVICE"}
    '';
  };

  services.easytier = {
    enable = true;
    package = easytier;

    instances.repeater = {
      environmentFiles = [ config.sops.templates."repeater-easytier.env".path ];
      settings = {
        instance_name = "";
        hostname = "aliyun-node";
        network_name = "mingvpn";
        ipv4 = "10.8.0.2";
        listeners = [
          "tcp://0.0.0.0:11010"
          "udp://0.0.0.0:11010"
        ];
        peers = [ ];
      };
      extraSettings.flags = {
        disable_upnp = true;
        enable_ipv6 = false;
        latency_first = true;
      };
    };
  };
}
