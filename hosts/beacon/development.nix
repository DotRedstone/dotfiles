# ---
# Module: Beacon Development Tools
# Description: 提供通用语言工具链和按项目加载的开发环境
# Scope: Home Manager
# ---

{ pkgs, ... }:

let
  # EDK2 CLANGPDB 专用上游 LLVM/LLD 工具链；刻意不加入全局 PATH，避免覆盖 Xcode clang 干扰 XNU 编译。
  edk2Llvm = pkgs.symlinkJoin {
    name = "edk2-llvm-toolchain";
    paths = with pkgs.llvmPackages; [
      clang-unwrapped
      llvm
      lld
    ];
  };
in
{
  home.packages = with pkgs; [
    python3
    uv
    nodejs
    go
    rustup
    jdk21
    cmake
    ninja
    pkg-config

    # 固件 / 内核 / IPSW / 着色器构建工具链
    dtc
    mtools
    zstd
    bison
    glslang
    ipsw
    openssl
    openssl.dev
  ];

  home.file.".local/share/edk2-llvm".source = edk2Llvm;

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    # 现机已有 .zshrc；接管该文件前手动合并 hook，避免首次切换覆盖用户配置。
    enableZshIntegration = false;
  };
}
