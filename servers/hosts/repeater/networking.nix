# ---
# Module: Repeater Networking
# Description: Open retained public service ports and keep IPv4-only DHCP on the Aliyun uplink
# Scope: Host
# ---

{ lib, ... }: {
  networking.firewall = {
    allowedTCPPorts = [
      80
      443
      8443
      11010
      25565
    ];
    allowedUDPPorts = [
      11010
      24454
    ];
  };

  systemd.network.networks."10-wan".networkConfig = {
    DHCP = lib.mkForce "ipv4";
    IPv6AcceptRA = lib.mkForce false;
    LinkLocalAddressing = "no";
  };
}
