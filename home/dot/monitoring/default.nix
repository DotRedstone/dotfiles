# ---
# Module: Monitoring Tools
# Description: GPU diagnostics for Intel, Vulkan and OpenGL
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  home.packages = with pkgs; [
    intel-gpu-tools
    vulkan-tools
    mesa-demos
  ];
}
