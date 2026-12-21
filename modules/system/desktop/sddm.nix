# ---
# Module: Desktop - SDDM
# Description: 配置 SDDM 和 Warden Live 登录界面
# Scope: System
# ---

{ lib, pkgs, inputs, ... }:
let
  # 保留原主题作为回退，认证和会话策略由系统模块管理。
  useWardenLive = true;
  wardenLive = pkgs.runCommand "warden-live-sddm" { } ''
    mkdir -p "$out/share/sddm/themes"
    cp -r ${./warden-live} "$out/share/sddm/themes/warden-live"
  '';
in {
  imports = [ inputs.silent-sddm.nixosModules.default ];

  services.xserver.enable = true;
  environment.systemPackages = lib.optional useWardenLive wardenLive;

  services.displayManager.sddm = {
    enable = true;
    autoNumlock = true;
    theme = lib.mkIf useWardenLive "warden-live";
    # KWin 在登录界面初始化键盘输入时可能崩溃；仅登录界面使用 X11，
    # 不改变用户选择的 Niri Wayland 会话。
    wayland.enable = lib.mkForce false;
    extraPackages = [ pkgs.bibata-cursors ];
    settings = {
      General = {
        Numlock = "on";
      };
      Theme = {
        CursorTheme = "Bibata-Modern-Classic";
        CursorSize = 24;
      };
      Users = {
        HideUsers = "devguest";
        RememberLastUser = true;
        RememberLastSession = true;
      };
    };
  };

  programs.silentSDDM = {
    enable = !useWardenLive;
    theme = "rei";
  };

  # 登录界面光标主题
  systemd.services.display-manager = {
    environment = {
      XCURSOR_PATH = "/run/current-system/sw/share/icons";
    };
  };
}
