# ---
# Module: Ghostty
# Description: GPU 加速、原生 Wayland 的默认终端模拟器
# Scope: Home Manager
# ---

{ config, pkgs, ... }:

let
  dotfilesGhostty = "${config.home.homeDirectory}/.dotfiles/home/dot/ghostty";
in {
  home.packages = [ pkgs.ghostty ];
  xdg.configFile."ghostty/dialog.css".source = ./dialog.css;

  # 由 Niri 持有终端进程，重载用户服务时不打断正在运行的 Shell。
  systemd.user.services.warden-ghostty-prewarm = {
    Unit = {
      Description = "Start Ghostty without opening a terminal window";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "warden-ghostty-prewarm" ''
        set -eu
        if [[ $(${pkgs.systemd}/bin/busctl --user --timeout=1s call org.freedesktop.DBus \
          /org/freedesktop/DBus org.freedesktop.DBus NameHasOwner s com.mitchellh.ghostty) == "b true" ]]; then
          exit 0
        fi
        exec niri msg action spawn -- ${pkgs.ghostty}/bin/ghostty \
          --gtk-single-instance=true --initial-window=false --quit-after-last-window-closed=false
      '';
    };
  };
  systemd.user.timers.warden-ghostty-prewarm = {
    Unit = {
      Description = "Delay Ghostty startup until after login";
      PartOf = [ "graphical-session.target" ];
    };
    Timer = {
      OnActiveSec = "7s";
      AccuracySec = "1s";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # 登录外壳由 Bash 转入 Fish 时，Ghostty 可能只注入 Bash 集成。
  # 复用随包提供的目录与提示符上报，避免分屏继承过期路径。
  programs.fish.interactiveShellInit = ''
    if test "$TERM_PROGRAM" = ghostty; and test "$TERM" = xterm-ghostty
        if not functions -q __ghostty_setup; and not functions -q __ghostty_mark_prompt_start
            source ${pkgs.ghostty}/share/ghostty/shell-integration/fish/vendor_conf.d/ghostty-shell-integration.fish
        end
    end
  '';

  # 配置从主仓库直接读取，便于 Ghostty 热重载。
  xdg.configFile."ghostty/config" = {
    source = config.lib.file.mkOutOfStoreSymlink "${dotfilesGhostty}/config";
    force = true;
  };
}
