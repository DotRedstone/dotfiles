#!/usr/bin/env bash
# 在临时目录中验证已应用 surfaces.patch 的 DMS UI。
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
ui=$(realpath "${1:?需要 DMS UI 目录}")
runner=$(command -v qmltestrunner)
out=$(realpath -m work/rice3-keys)
mkdir -p "$out"
tmp=$(mktemp -d "$out/check.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir -m 700 "$tmp"/{home,runtime,Common,Modals}
cp "$ui"/Common/{KeyUtils,KeybindActions}.js "$tmp/Common/"
cp "$ui/Modals/KeybindsContent.qml" "$tmp/Modals/"
cd "$tmp"
cat > session.conf <<EOF_DBUS
<busconfig><type>session</type><listen>unix:tmpdir=$tmp/runtime</listen></busconfig>
EOF_DBUS
chmod u+w Modals/KeybindsContent.qml
# 已接入时只在临时副本还原旧逻辑，最后与同一基线比较。
if patch --dry-run --force --reverse --fuzz=0 -p1 < "$here/search.patch" >/dev/null; then
    patch --force --reverse --fuzz=0 -p1 < "$here/search.patch"
fi
cp Modals/KeybindsContent.qml baseline.qml.txt
for state in before after; do
    if [[ $state == after ]]; then
        patch --batch --forward --fuzz=0 -p1 < "$here/search.patch"
    fi
    # 仅保留 Qt 导入，用无服务的测试控件替代 Quickshell 和 DCommon。
    sed -e '/^import Quickshell/d; /^import qs\./d' \
        -e '/^    ShortcutInhibitor {/,/^    }/d' \
        -e '/^    id: content/r '"$here"'/stubs.qml.inc' \
        -e 's/KeybindsService/mockService/g; s/Theme\./paletteMock./g; s/I18n.tr(/translateMock(/g' \
        Modals/KeybindsContent.qml > Modals/Panel.qml
    for scale in 1 1.75; do
        if [[ $scale == 1 ]]; then
            screen='{"width":2560,"height":1440}'
        else
            screen='{"width":3072,"height":1920}'
        fi
        printf '{"screens":[%s]}\n' "$screen" > screen.json
        sed "s|@SCALE@|$scale|g; s|@STATE@|$state|g; s|@PREVIEW@|$out/$state-$scale|g" "$here/tst_keys.qml" > tst_keys.qml
        env -i PATH="$PATH" HOME="$tmp/home" TMPDIR="$tmp" XDG_RUNTIME_DIR="$tmp/runtime" \
            LANG=C.UTF-8 QT_QPA_PLATFORM=offscreen:configfile=screen.json QT_QUICK_BACKEND=software QT_SCALE_FACTOR="$scale" \
            QML_IMPORT_PATH="${QML_IMPORT_PATH:-}" QT_PLUGIN_PATH="${QT_PLUGIN_PATH:-}" \
            dbus-run-session --config-file=session.conf -- "$runner" -input "$tmp/tst_keys.qml"
    done
done
patch --batch -R --fuzz=0 -p1 < "$here/search.patch"
cmp Modals/KeybindsContent.qml baseline.qml.txt
