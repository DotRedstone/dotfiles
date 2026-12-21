# ---
# Module: Chrome Switchboard
# Description: Unified entry point for Chrome package, flags, and UI tweaks
# Scope: Home Manager
# ---

{ ... }: {
  imports = [
    ./package.nix
    ./flags.nix
    # ./extensions.nix  # 按需启用，默认保留浏览器自身的扩展管理。
    ./vertical-tabs.nix
    ./theme.nix
  ];
}
