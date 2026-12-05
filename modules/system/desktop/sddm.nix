# ---
# Module: Desktop - SDDM
# Description: SDDM display manager and SilentSDDM theme configuration
# Scope: System
# ---

{ lib, pkgs, inputs, ... }: {
  imports = [ inputs.silent-sddm.nixosModules.default ];

  services.xserver.enable = true;

  services.displayManager.sddm = {
    enable = true;
    autoNumlock = true;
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
    enable = true;
    theme = "rei";
  };

  # 登录界面光标主题
  systemd.services.display-manager = {
    environment = {
      XCURSOR_PATH = "/run/current-system/sw/share/icons";
    };
  };
}
