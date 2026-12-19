#!/usr/bin/env bash
# 隔离验证根目录交换和快捷键切换。使用真实 GNU mv，Btrfs 操作用目录替身。
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

desktop="$repo/home/dot/desktop-shells"
binds="$tmp/config/binds.kdl"
switch_binds() {
    bash "$desktop/switch-binds.sh" "$1" "$tmp/config" "$desktop/dms-binds.kdl" "$desktop/clavis-binds.kdl"
}
switch_binds dms
cmp "$binds" "$desktop/dms-binds.kdl"
switch_binds clavis
cmp "$binds" "$desktop/clavis-binds.kdl"
switch_binds clavis
switch_binds dms
cmp "$binds" "$desktop/dms-binds.kdl"
echo '// custom' >> "$binds"
cp "$binds" "$tmp/custom"
switch_binds dms
cmp "$binds" "$tmp/custom"
switch_binds clavis
switch_binds dms
cmp "$binds" "$tmp/custom"

# 每次在单独的 Bash 进程运行，确保故障路径上的 errexit 与 initrd 一致。
btrfs() {
    case "$2" in
        show) test -f "$3/marker" ;;
        snapshot) [[ $scenario != snapshot ]] && cp -r "$3" "$4" ;;
        delete) command mv "$4" "$4.removed" ;;
        *) return 1 ;;
    esac
}
mv() {
    if [[ $scenario == exchange ]]; then return 1; fi
    command mv "$@"
}
export -f btrfs mv
export scenario
for scenario in success blank-missing snapshot exchange; do
    mkdir "$tmp/$scenario"
    cd "$tmp/$scenario"
    mkdir @ @blank old_roots
    echo current > @/marker
    if [[ $scenario != blank-missing ]]; then echo clean > @blank/marker; fi
    for name in 2000-01-{01..16}_01:02:03 user-data; do
        mkdir "old_roots/$name"
        touch "old_roots/$name/marker"
    done
    result=0
    bash "$repo/modules/system/boot/rotate-root.sh" || result=$?
    [[ -e old_roots/user-data/marker ]]
    if [[ $scenario == success ]]; then
        [[ $result == 0 && $(cat @/marker) == clean ]]
        grep -qx current old_roots/*/marker
        [[ $(find old_roots -name '*.removed' | wc -l) == 2 ]]
    else
        [[ $result != 0 && $(cat @/marker) == current ]]
        [[ -z $(find old_roots -name '*.removed') ]]
    fi
done
echo "Warden 根目录交换及桌面快捷键回归测试通过"
