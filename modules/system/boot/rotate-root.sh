# shellcheck shell=bash
# 由 initrd 在 Btrfs 顶层调用。仅在快照创建与交换都成功后清理旧根。
set -euo pipefail
export LC_ALL=C
[[ ! -L @ && ! -L @blank && ! -L old_roots ]] || exit 1
btrfs subvolume show @blank >/dev/null
btrfs subvolume show @ >/dev/null
mkdir -p old_roots
previous="old_roots/$(date '+%Y-%m-%d_%H:%M:%S')"
if [[ -e $previous || -L $previous ]]; then
  echo "Rollback destination already exists: $previous" >&2
  exit 1
fi

# 交换两个目录项，失败或中断时 @ 仍然存在。禁止退化成复制。
btrfs subvolume snapshot @blank "$previous"
mv --exchange --no-copy -T @ "$previous"

# 只清理本服务命名的子卷，保留最近 15 份。
roots=()
for path in old_roots/*; do
  if [[ ! -L $path && "$path" =~ ^old_roots/[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}:[0-9]{2}:[0-9]{2}$ ]] &&
    btrfs subvolume show "$path" >/dev/null 2>&1; then
    roots+=("$path")
  fi
done
for ((i = 0; i < ${#roots[@]} - 15; i++)); do
  btrfs subvolume delete -R "${roots[i]}" ||
    echo "Warning: failed to delete old root ${roots[i]}" >&2
done
