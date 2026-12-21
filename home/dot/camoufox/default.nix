# ---
# Module: Camoufox Switchboard
# Description: Anti-detect Firefox browser, CLI launcher, and GUI manager
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  camoufox = pkgs.callPackage ./package.nix { };
  onePasswordExtension = pkgs.callPackage ./onepassword-extension.nix { };
  googleQrSmsHelper = pkgs.callPackage ./google-qr-sms-helper.nix { };
  common = import ./common.nix {
    inherit pkgs;
    defaultExtensions = [ onePasswordExtension ];
    extensions = [ googleQrSmsHelper ];
  };
  launcher = import ./launcher.nix { inherit pkgs camoufox common; };
  gui = import ./gui.nix { inherit pkgs common launcher; };
in
{
  home.packages = [
    camoufox
    launcher
    gui
  ];

  xdg.desktopEntries.camoufox-manager = {
    name = "Camoufox 多账号管理";
    genericName = "防关联指纹浏览器管理";
    comment = "管理独立设备指纹与代理端口的 Camoufox 账号";
    exec = "camoufox-manager";
    icon = "camoufox-manager";
    terminal = false;
    categories = [ "Network" "WebBrowser" ];
  };
}
