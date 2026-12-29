#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p work
sandbox=$(mktemp -d "$PWD/work/test.XXXXXXXX")
trap 'rm -rf "$sandbox"' EXIT
export TMPDIR="$sandbox" HOME="$sandbox" XDG_CONFIG_HOME="$sandbox/config" XDG_CACHE_HOME="$sandbox/cache"
export XDG_STATE_HOME="$sandbox/state" XDG_DATA_HOME="$sandbox/data" QT_QPA_PLATFORM=offscreen
unset DBUS_SESSION_BUS_ADDRESS WAYLAND_DISPLAY DISPLAY
# 缩短 Unix socket 路径，避免深层工作树超过 sun_path 上限。
exec 9<"$sandbox"
export XDG_RUNTIME_DIR="/proc/$$/fd/9"
qalc=$(realpath "$(command -v qalc)")
sed "s|@qalc@|$qalc|" QuickCalc.qml > "$sandbox/QuickCalc.qml"
cp test.qml timeout.qml "$sandbox/"
check() {
    timeout 6 qs -p "$sandbox/$1.qml" 2>&1 | tee "$sandbox/$1.log"
    grep -q "PASS $2" "$sandbox/$1.log"
}
check test results
# 用固定的 sleep 代替计算进程，覆盖运行中取消与外层超时。
sed "s|command: .*|command: [\"$(type -P sleep)\", \"5\"]|" QuickCalc.qml > "$sandbox/QuickCalc.qml"
check timeout timeout
