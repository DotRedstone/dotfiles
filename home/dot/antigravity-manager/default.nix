# ---
# Module: Antigravity Manager
# Description: 安装无 AI 反代网关的账号管理器及配套 am 命令
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  home.packages = [ (pkgs.callPackage ./package.nix { }) ];
}
