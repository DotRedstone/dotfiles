#!/usr/bin/env bash
# 仅将与模板完全一致的文件视为自动生成的 Clavis 快捷键。
set -euo pipefail
dir=$2
active="$dir/binds.kdl"
backup="$dir/binds.dms.kdl"
dms=$3
clavis=$4

mkdir -p "$dir"
touch "$dir/wpblur.kdl" "$dir/windowrules.kdl"
tmp=
trap 'rm -f "$tmp"' EXIT
replace() {
    tmp=$(mktemp "$dir/.binds.XXXXXXXX")
    cat "$1" > "$tmp"
    mv -T "$tmp" "$2"
}

is_clavis=false
if [[ -s $active ]]; then
    if cmp -s "$active" "$clavis"; then
        is_clavis=true
    elif (( $? != 1 )); then
        echo "无法比较快捷键模板" >&2
        exit 1
    fi
fi

case "$1" in
    dms)
        if [[ ! -s $active || $is_clavis == true ]]; then
            if [[ -s $backup ]]; then
                replace "$backup" "$active"
            else
                replace "$dms" "$active"
            fi
        fi
        ;;
    clavis)
        if [[ $is_clavis == false ]]; then
            if [[ -s $active ]]; then replace "$active" "$backup"; fi
            replace "$clavis" "$active"
        fi
        ;;
    *) exit 64 ;;
esac
