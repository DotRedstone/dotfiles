#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python=${PYTHON:-python3}
if [[ -z ${PYTHON:-} ]] && ! "$python" -c 'import PySide6.QtQuick' 2>/dev/null; then
    for lib in /nix/store/*-python*-env/lib/python*/site-packages/PySide6/QtQuick.abi3.so; do
        if [[ -f $lib ]]; then python="${lib%/lib/*}/bin/python3"; break; fi
    done
fi
qt=$("$python" -c 'from PySide6.QtCore import qVersion; print(qVersion())')
for dir in /nix/store/*-qtdeclarative-"$qt"; do
    if [[ -x $dir/libexec/qmlcachegen ]]; then
        export QMLCACHEGEN="$dir/libexec/qmlcachegen" QML2_IMPORT_PATH="$dir/lib/qt-6/qml"
        break
    fi
done
for dir in /nix/store/*-qtsvg-"$qt"/lib/qt-6/plugins; do
    if [[ -d $dir ]]; then export QT_PLUGIN_PATH="$dir"; break; fi
done
export QMLCACHEGEN=${QMLCACHEGEN:-qmlcachegen}
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS QT_SCREEN_SCALE_FACTORS
export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_IM_MODULE=compose QML_DISABLE_DISK_CACHE=1
mkdir -p result-preview
sandbox=$(mktemp -d "$PWD/result-preview/home.XXXXXXXX")
trap 'rm -rf -- "$sandbox"' EXIT
export HOME="$sandbox" TMPDIR="$sandbox" PYTHONNOUSERSITE=1
unset PYTHONOPTIMIZE
export XDG_CACHE_HOME="$HOME/cache" XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/share" XDG_RUNTIME_DIR="$HOME"
SCREEN=internal QT_SCALE_FACTOR=1.75 "$python" -B preview.py "$@"
SCREEN=external QT_SCALE_FACTOR=1 "$python" -B preview.py "$@"
