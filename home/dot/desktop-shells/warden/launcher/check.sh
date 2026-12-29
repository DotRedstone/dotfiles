#!/usr/bin/env bash
# 仅使用离屏 Qt、私有会话总线和合成数据。参数为 DMS UI 根目录和预览目录。
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
ui=$(realpath "${1:?需要 DMS UI 目录}")
out=$(realpath -m "${2:?需要预览目录}")
mkdir -p "$out"
tmp=$(mktemp -d "$out/test.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
printf '%s\n' '<busconfig><type>session</type><listen>unix:tmpdir=.</listen></busconfig>' > "$tmp/bus.conf"

cd "$tmp"
for scale in 1 1.75; do
    size=2560,1440
    if [[ $scale == 1.75 ]]; then size=3072,1920; fi
    printf '{"screens":[{"width":%d,"height":%d,"logicalDpi":96}]}\n' \
        "${size%,*}" "${size#*,}" > screen.json
    for stage in before after default; do
        env -i PATH="$PATH" LANG=C.UTF-8 HOME="$tmp" TMPDIR="$tmp" XDG_RUNTIME_DIR="$tmp" \
            XDG_DATA_DIRS="$tmp" XDG_CONFIG_DIRS="$tmp" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$tmp/none" \
            QT_QPA_PLATFORM=offscreen:configfile=screen.json QT_QUICK_BACKEND=software QT_IM_MODULE=compose QT_SCALE_FACTOR="$scale" \
            ${FONTCONFIG_FILE:+FONTCONFIG_FILE="$FONTCONFIG_FILE"} ${QT_PLUGIN_PATH:+QT_PLUGIN_PATH="$QT_PLUGIN_PATH"} \
            ${QML_IMPORT_PATH:+QML_IMPORT_PATH="$QML_IMPORT_PATH"} \
            dbus-run-session --config-file="$tmp/bus.conf" -- python3 -B "$here/test.py" "$ui" "$out" "$stage"
    done
done
