# ---
# Module: Zen Browser - Profile
# Description: Main Zen Browser profile definition and global settings
# Scope: Home Manager
# ---

{ pkgs, config, ... }:

let
  zen = config.programs.zen-browser.finalPackage;
  zenLib = "${zen}/lib/zen-bin-${zen.version}";
in
{
  programs.zen-browser = {
    enable = true;
    profiles.dot = {
      id = 0;
      isDefault = true;
      name = "dot";
    };
  };

  # bin 下是包装脚本。直接预读引擎与资源包，避免启动浏览器或访问用户配置。
  programs.appPrewarm.apps.zen.files = [
    "${zenLib}/zen"
    "${zenLib}/libxul.so"
    "${zenLib}/omni.ja"
    "${zenLib}/browser/omni.ja"
  ];

  # CLI wrapper so 'zen' command runs zen-beta
  home.packages = [
    (pkgs.writeShellScriptBin "zen" ''
      export MOZ_ENABLE_WAYLAND=1
      exec ${zen}/bin/zen-beta "$@"
    '')
  ];
}
