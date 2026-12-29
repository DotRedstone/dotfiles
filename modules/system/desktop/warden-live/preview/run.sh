#!/usr/bin/env bash
# 只使用本机已有的 Python、Qt 及 librsvg。NixOS 上允许从 store 补齐未进 PATH 的工具。
set -eu
cd "$(dirname "$0")"
python=${PYTHON:-python3}
if [[ -z ${PYTHON:-} ]] && ! "$python" -c 'import PySide6.QtQuick' 2>/dev/null; then
    for lib in /nix/store/*-python*-env/lib/python*/site-packages/PySide6/QtQuick.abi3.so; do
        if [[ -f $lib ]]; then python="${lib%/lib/*}/bin/python3"; break; fi
    done
fi
version=$("$python" -c 'from PySide6.QtCore import qVersion; print(qVersion())')
if [[ $("$python" -c 'import PySide6; print(PySide6.__file__)') == /nix/store/* ]]; then
    for path in /nix/store/*-qtdeclarative-"$version"/lib/qt-6/qml; do
        if [[ -d $path ]]; then export QML2_IMPORT_PATH="$path"; break; fi
    done
    for path in /nix/store/*-qtsvg-"$version"/lib/qt-6/plugins; do
        if [[ -d $path ]]; then export QT_PLUGIN_PATH="$path"; break; fi
    done
fi
if ! command -v rsvg-convert >/dev/null; then
    for path in /nix/store/*-librsvg-*/bin/rsvg-convert; do
        if [[ -x $path ]]; then export PATH="${path%/*}:$PATH"; break; fi
    done
fi
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS QT_SCREEN_SCALE_FACTORS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_SCALE_FACTOR=1
export QML_DISABLE_DISK_CACHE=1 QT_IM_MODULE=compose RAYON_NUM_THREADS=1
exec "$python" -B preview.py "$@"
