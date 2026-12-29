# 保留 DMS 传入的逻辑路径和目录顺序，避免同名图标换源后误用旧索引。
set -euo pipefail
action=$1
count=$2
shift 2
themes=("${@:1:count}")
shift "$count"

# XDG 允许列出尚不存在的目录。只把实际存在的目录交给 find。
loose=()
for dir in "$@"; do
    if [[ -d $dir ]]; then loose+=("$dir"); fi
done
loose_args=(-maxdepth 1 '(' -name '*.svg' -o -name '*.png' -o -name '*.xpm' ')')
if [[ $action == loose ]]; then
    if (( ${#loose[@]} )); then
        exec find -L "${loose[@]}" "${loose_args[@]}"
    fi
    exit 0
fi

# 只有 Warden 构建的回退集保证子目录为实体目录，符号链接只指向 SVG 文件。
# 同名的用户主题以及其他继承目录仍按上游规则跟随所有链接。
is_fallback() {
    [[ $1 =~ ^/nix/store/[a-z0-9]{32}-warden-icon-fallback/share/icons/MonetCraft-Fallback-(Light|Dark)$ ]]
}

theme_args=('(' -name '*.svg' -o -name '*.png' ')')
if [[ $action == scan ]]; then
    batch=()
    for i in "${!themes[@]}"; do
        dir=${themes[i]}
        if [[ $dir == */MonetCraft-Fallback-* ]] && target=$(realpath -e -- "$dir") && is_fallback "$target"; then
            if (( ${#batch[@]} )); then
                find -L "${batch[@]}" "${theme_args[@]}"
                batch=()
            fi
            # 只信任 Nix 构建的单行索引。旧版回退集沿用逐文件扫描。
            if [[ -r $target/dms-index-v1.tsv ]]; then
                printf '@%s\t' "$i"
                cat "$target/dms-index-v1.tsv"
            else
                find -H "$dir" "${theme_args[@]}"
            fi
        else
            batch+=("$dir")
        fi
    done
    if (( ${#batch[@]} )); then
        exec find -L "${batch[@]}" "${theme_args[@]}"
    fi
    exit 0
fi

# 只读回退集以 Nix 路径标识。可变目录还要检查文件增删、原地更新及链接切换。
{
    resolved=$(realpath -e -- "${themes[@]}")
    mapfile -t targets <<< "$resolved"
    mutable=()
    for i in "${!themes[@]}"; do
        printf '%s\0%s\0' "${themes[i]}" "${targets[i]}"
        if ! is_fallback "${targets[i]}"; then mutable+=("${themes[i]}"); fi
    done
    if (( ${#mutable[@]} )); then
        find -L "${mutable[@]}" "${theme_args[@]}" -printf '%p\0%i:%T@:%s\0'
    fi
    if (( ${#loose[@]} )); then
        find -L "${loose[@]}" "${loose_args[@]}" -printf '%p\0%i:%T@:%s\0'
    fi
} | sha256sum
