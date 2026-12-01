# ---
# Module: Beacon Development Tools
# Description: 提供通用语言工具链和按项目加载的开发环境
# Scope: Home Manager
# ---

{ pkgs, ... }:

{
  home.packages = with pkgs; [
    python3
    uv
    nodejs
    go
    rustc
    cargo
    jdk21
    llvmPackages.clang
    cmake
    ninja
    pkg-config
  ];

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    # 现机已有 .zshrc；接管该文件前手动合并 hook，避免首次切换覆盖用户配置。
    enableZshIntegration = false;
  };
}
