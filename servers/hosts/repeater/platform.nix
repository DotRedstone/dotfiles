# ---
# Module: Repeater Platform
# Description: Configure the generic QEMU platform and cloud-console boot behavior
# Scope: Host
# ---

{ modulesPath, lib, ... }: {
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot.kernelParams = [
    "console=tty0"
    "console=ttyS0,115200n8"
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
