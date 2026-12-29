#!/usr/bin/env bash
# 从仓库根目录运行，参数为已应用 Warden 基础补丁的 DMS UI 目录。
set -euo pipefail
src=$(realpath "$1")
here=$(realpath "$(dirname "$0")")
mkdir -p work/rice3-osd
out=$(mktemp -d "$PWD/work/rice3-osd/check.XXXXXXXX")
echo "$out"
cd "$out"
mkdir -p Modules/OSD run
chmod 700 run
cp -r "$here/test/." .
cp -r "$src/DCommon" .
cp "$src"/Modules/OSD/{OsdIcon,OsdLevelRow}.qml Modules/OSD/
chmod u+w Modules/OSD/OsdLevelRow.qml
if ! patch --force --dry-run --reverse --fuzz=0 -p1 < "$here/level.patch" >/dev/null; then
    patch --batch --forward --fuzz=0 -p1 < "$here/level.patch"
fi
patch --batch --dry-run --reverse --fuzz=0 -p1 < "$here/level.patch"
cat > bus.conf <<BUS
<busconfig><type>session</type><listen>unix:tmpdir=$PWD/run</listen>
<policy context="default"><allow send_destination="*"/><allow own="*"/></policy></busconfig>
BUS
for view in '1755 1097 1.75' '2560 1440 1'; do
    read -r width height scale <<< "$view"
    for mode in light dark; do
        name="$width-$mode"
        env -i PATH="$PATH" LANG=C.UTF-8 HOME="$out" TMPDIR="$out/run" XDG_RUNTIME_DIR=/proc/self/cwd/run \
            QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_SCALE_FACTOR="$scale" \
            VIEW_WIDTH="$width" VIEW_HEIGHT="$height" MODE="$mode" OUTPUT="$out/$name.png" \
            dbus-run-session --config-file=bus.conf -- timeout 8 qs -p "$out/shell.qml" > "$name.log" 2>&1
        grep 'OSD PASS' "$name.log"
        if grep -E 'WARN|ERROR|Error:' "$name.log"; then exit 1; fi
    done
done
