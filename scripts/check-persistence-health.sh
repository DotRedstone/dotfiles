#!/usr/bin/env bash
# Warden 实机只读检查，不执行挂载、快照或切换。
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
fail() { echo "检查失败：$*" >&2; exit 1; }

root_device=$(findmnt -nro SOURCE --nofsroot -M / -t btrfs) || fail "当前根文件系统不是 Btrfs"
for mount in / /home /nix /persist /var/log /swap; do
    case "$mount" in
        /) expected=/@ ;;
        /var/log) expected=/@log ;;
        *) expected="/@${mount#/}" ;;
    esac
    source=$(findmnt -nro SOURCE --nofsroot -M "$mount" -t btrfs) || fail "$mount 未挂载 Btrfs"
    [[ $source == "$root_device" ]] || fail "$mount 与根设备不一致"
    [[ $(findmnt -nro FSROOT -M "$mount") == "$expected" ]] || fail "$mount 子卷不是 $expected"
    echo "已核对 $mount ($expected)"
done

findmnt -n -M /persist -O rw >/dev/null || fail "/persist 未以读写方式挂载"
sudo test -w /persist || fail "/persist 不可写"
[[ $(sudo btrfs property get /persist ro) == ro=false ]] || fail "/persist 子卷为只读或查询失败"
sudo btrfs subvolume list -a / | awk '$NF == "@blank" || $NF == "<FS_TREE>/@blank" { found=1 } END { exit !found }' ||
    fail "未发现顶层 @blank 快照源"

for user in dot root; do
    path="/persist/secrets/$user.passwd"
    sudo test -f "$path" || fail "$path 缺失"
    [[ $(sudo stat -c '%a:%U:%G' "$path") == 600:root:root ]] || fail "$path 权限或属主异常"
    sudo grep -q '^\$6\$' "$path" || fail "$path 不符合当前 SHA-512 密码格式"
done

if grep -rE -l '"/(etc/(shadow|passwd|group|gshadow)|var/log)"' "$repo/modules/system/persistence/"; then
    fail "发现禁止的持久化路径"
elif [[ $? != 1 ]]; then
    fail "无法检查持久化模块"
fi

systemctl is-active --quiet persist-snapshot.timer || fail "每日快照定时器未运行"
[[ $(systemctl show -p Result --value persist-snapshot.service) == success ]] ||
    fail "每日快照服务状态异常"
echo "挂载、凭据文件和定时器检查通过。请另行确认最近的恢复点可用。"
