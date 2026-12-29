#!/usr/bin/env bash
# 在此目录执行 bash check.sh [GNOME Portal ELF]，结果写入 result-preview/。
# 需要 Weston 16、gresource、Python 3 + PyGObject、GTK 4.24、libadwaita 1.10 和对应开发头文件。
# Nix 环境通过 PORTAL_TEST_DATA 显式传入 Adwaita 图标与 GSettings schemas 的数据目录。
set -euo pipefail
cd "$(dirname "$0")"
service=/run/current-system/sw/share/dbus-1/services/org.freedesktop.impl.portal.desktop.gnome.service
backend=${1:-$(dirname "$(sed -n 's/^Exec=//p' "$service")")/.xdg-desktop-portal-gnome-wrapped}
if [[ ! -f "$backend" ]]; then
  echo "找不到 GNOME Portal ELF，请将包含 GResource 的文件路径作为首个参数。" >&2
  exit 1
fi
mkdir -p result-preview
scratch=$(mktemp -d "$PWD/.s.XXXXXX")
trap 'rm -rf -- "$scratch"' EXIT

# 预览直接调用后端同一份样式绑定，避免在 Python 中复制回退逻辑。
pkg-config --exists libadwaita-1
read -ra flags <<< "$(pkg-config --cflags --libs libadwaita-1)"
TMPDIR="$scratch" cc -shared -fPIC -x c -o "$scratch/style.so" - "${flags[@]}" <<'C'
#include "screencast-style.h"
void bind_style(GtkWidget *widget) { warden_bind_screencast_style(widget); }
C

# 隔离用户总线、显示、配置与缓存。只把后端 ELF 作为 gresource 的输入。
preview() {
  local mode=${4:-default}
  local -a debug=()
  if [[ $mode == adw-high ]]; then
    debug=(ADW_DEBUG_HIGH_CONTRAST=1)
  fi
  env -i "${debug[@]}" PATH="$PATH" LANG=C.UTF-8 HOME="$scratch" TMPDIR="$scratch" \
    XDG_RUNTIME_DIR="$scratch" XDG_DATA_DIRS="${PORTAL_TEST_DATA:-/usr/share}" \
    PYTHONPATH="${PYTHONPATH:-}" GI_TYPELIB_PATH="${GI_TYPELIB_PATH:-}" \
    DBUS_SESSION_BUS_ADDRESS=disabled: DBUS_SYSTEM_BUS_ADDRESS=disabled: \
    GSETTINGS_BACKEND=memory GTK_A11Y=none GIO_USE_VFS=local \
    XCURSOR_THEME="${XCURSOR_THEME:-default}" XCURSOR_PATH="${XCURSOR_PATH:-/usr/share/icons}" \
    GDK_BACKEND=wayland GSK_RENDERER=cairo \
    timeout 20s weston --backend=headless --renderer=pixman --no-config \
      --socket=preview --width="$1" --height="$2" --log="$scratch/weston.log" \
      -- python3 -B preview.py "$backend" "$1" "$2" "$3" "$mode"
  test -f "$scratch/pass-$3-$mode"
}

preview 2560 1440 1
preview 1755 1097 1.75

# 另起干净进程，按 Warden 的实际用户样式入口验证文件加载及启动时高对比。
gtk="$scratch/.config/gtk-4.0"
mkdir -p "$gtk"
echo '@import url("noctalia.css");' > "$gtk/gtk.css"
printf '%s\n' '@define-color warden_selection #eaddff;' \
  '@define-color warden_on_selection #271448;' > "$gtk/noctalia.css"
preview 2560 1440 1 user-file
preview 2560 1440 1 adw-high
