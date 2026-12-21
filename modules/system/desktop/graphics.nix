# ---
# Module: Desktop - Graphics
# Description: Hardware acceleration and Intel graphics drivers
# Scope: System
# ---

{ pkgs, ... }: {
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      intel-media-driver
      libvdpau-va-gl
      intel-compute-runtime
    ];
  };
}
