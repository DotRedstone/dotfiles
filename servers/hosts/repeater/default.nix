# ---
# Module: Repeater Host Entry
# Description: Declarative profile for the Aliyun ECS relay and application node
# Scope: Host
# ---

{ ... }: {
  imports = [
    ./boot.nix
    ./disko.nix
    ./hardware-configuration.nix
    ./networking.nix
    ./platform.nix
    ./infra
    ./services
    ../../modules/server
    ../../modules/services
  ];

  networking.hostName = "repeater";

  nix.settings.trusted-users = [ "dot" ];

  # Preserve the existing UID for dot and keep the astrbot user declared so
  # switch-to-configuration does not remove the lingering user@astrbot service.
  users.users.dot.uid = 1001;
  users.groups.astrbot.gid = 995;
  users.users.astrbot = {
    uid = 995;
    group = "astrbot";
    isSystemUser = true;
    home = "/var/lib/astrbot";
    createHome = false;
  };

  sops = {
    defaultSopsFile = ../../secrets/repeater.yaml;
    defaultSopsFormat = "yaml";
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
  };

  system.stateVersion = "26.05";
}
