# ---
# Module: Desktop - SDDM
# Description: 配置 SDDM 和 Warden Live 登录界面
# Scope: System
# ---

{ lib, pkgs, inputs, ... }:
let
  # 保留原主题作为回退，认证和会话策略由系统模块管理。
  useWardenLive = true;
  cursorTheme = "Bibata-Modern-Classic";
  cursorSize = 48;
  cursorPath = "${pkgs.bibata-cursors}/share/icons";
  # 预览器和模拟身份只用于离屏验证，不随登录主题部署。
  themeSource = builtins.path {
    path = ./warden-live;
    name = "warden-live";
    filter = path: _: baseNameOf path != "preview";
  };
  wardenLive = pkgs.runCommand "warden-live-sddm" { } ''
    mkdir -p "$out/share/sddm/themes"
    cp -r ${themeSource} "$out/share/sddm/themes/warden-live"
  '';
in {
  imports = [ inputs.silent-sddm.nixosModules.default ];

  services.xserver.enable = true;
  # SDDM 在 Xsetup 之前设置根窗口指针可能失败，显式按尺寸加载 Xcursor。
  services.xserver.displayManager.setupCommands = ''
    printf 'Xcursor.theme: %s\nXcursor.size: %s\n' ${cursorTheme} ${toString cursorSize} | ${pkgs.xrdb}/bin/xrdb -merge -nocpp || true
    ${pkgs.xsetroot}/bin/xsetroot -xcf ${cursorPath}/${cursorTheme}/cursors/left_ptr ${toString cursorSize} || true
  '';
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
        GreeterEnvironment = "XCURSOR_THEME=${cursorTheme},XCURSOR_SIZE=${toString cursorSize},XCURSOR_PATH=${cursorPath}";
      };
      Theme = {
        CursorTheme = cursorTheme;
        CursorSize = cursorSize;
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
      XCURSOR_PATH = cursorPath;
    };
  };
}
