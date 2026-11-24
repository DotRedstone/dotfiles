# ---
# Module: Repeater Boot
# Description: Boot the repeater cloud VM from its UEFI system partition
# Scope: Host
# ---

{ ... }: {
  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 5;
    };
    efi.canTouchEfiVariables = false;
  };
}
