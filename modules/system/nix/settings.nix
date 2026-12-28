# ---
# Module: Nix - Settings
# Description: Global Nix package manager and Flake configuration
# Scope: System
# ---

{ ... }: {
  # 构建进程由守护进程派生，在 system.slice 内给其他系统服务让出 CPU。
  systemd.services.nix-daemon.serviceConfig.CPUWeight = 25;

  nix.settings = {
    # [Features]
    experimental-features = [ "nix-command" "flakes" ];
    
    # [Optimization]
    # Automatically hard-link identical files in the store to save Btrfs space
    auto-optimise-store = true;

    # [Network]
    connect-timeout = 5;
    fallback = true;

    # [Security]
    # Allow users in the wheel group to specify binary caches
    trusted-users = [ "root" "@wheel" ];
  };
}
