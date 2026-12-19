# ---
# Module: Desktop Shell Switcher
# Description: Provide a CLI helper to switch between DMS 2 and Clavis Shell at runtime
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  desktop-shell = pkgs.writeShellApplication {
    name = "desktop-shell";
    runtimeInputs = [
      pkgs.systemd
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.diffutils
    ];
    text = ''
      set -eu

      sync_tray_items() {
        for _ in $(seq 1 20); do
          busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1 && break
          sleep 0.25
        done

        for name in $(busctl --user list --no-legend 2>/dev/null | awk '{print $1}' | grep -E '^org\.(kde|freedesktop|ayatana)\.StatusNotifierItem-' || true); do
          busctl --user call org.kde.StatusNotifierWatcher /StatusNotifierWatcher org.kde.StatusNotifierWatcher RegisterStatusNotifierItem s "$name" >/dev/null 2>&1 || true
        done
      }

      stop_all_shells() {
        systemctl --user stop \
          dms.service \
          clavis-shell.service \
          clavis-clipboard.service
      }

      show_status() {
        for unit in dms.service clavis-shell.service clavis-clipboard.service; do
          state="$(systemctl --user is-active "$unit" 2>/dev/null || true)"
          printf '%-26s %s\n' "$unit:" "$state"
        done
      }

      cmd="''${1:-status}"
      case "$cmd" in
        status)
          show_status
          ;;
        dms|dms2|dux)
          echo "正在切换到 DMS 2 (Dux Shell)..."
          stop_all_shells
          systemctl --user start dms.service
          sync_tray_items
          show_status
          ;;
        clavis|qs)
          echo "正在切换到 Clavis Shell (StatIndet/quickshell)..."
          stop_all_shells
          ${pkgs.bash}/bin/bash ${./switch-binds.sh} clavis "''${XDG_CONFIG_HOME:-$HOME/.config}/niri/dms" \
            ${./dms-binds.kdl} ${./clavis-binds.kdl}
          systemctl --user start clavis-clipboard.service clavis-shell.service
          sync_tray_items
          show_status
          ;;
        *)
          echo "用法: desktop-shell <status|dms|clavis>" >&2
          exit 64
          ;;
      esac
    '';
  };
in
{
  home.packages = [
    desktop-shell
  ];
}
