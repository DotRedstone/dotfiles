# ---
# Module: Zellij Rounded Ribbons
# Description: 在内置标签和模式栏中使用等宽圆端帽
# Scope: Home Manager
# ---

{ pkgs, ... }:
{
  programs.zellij.package = pkgs.zellij.override {
    zellij-unwrapped = pkgs.zellij-unwrapped.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./rounded-ribbons.patch ];
      # 本机需重编完整的服务端，避免单个 LTO 任务占满可用内存。
      env = (old.env or { }) // {
        CARGO_PROFILE_RELEASE_LTO = "false";
        CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
      };
    });
  };
}
