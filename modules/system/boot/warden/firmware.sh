# 仅显式调用时调整固件。先以 BootNext 验证，再允许持久化。
fail() { echo "$*" >&2; exit 1; }
[[ $EUID == 0 ]] || fail "需要管理员权限"
action=${1:-status}
state=$(efibootmgr)
order=$(awk '/^BootOrder:/ {print $2}' <<<"$state")
next=$(awk '/^BootNext:/ {print $2}' <<<"$state")
current=$(awk '/^BootCurrent:/ {print $2}' <<<"$state")
[[ "$order" =~ ^[0-9A-Fa-f]{4}(,[0-9A-Fa-f]{4})*$ ]] || fail "无法确认启动顺序"
device=$(findmnt -n -o SOURCE --mountpoint "$esp")
uuid=$(lsblk -ndo PARTUUID "$device")
[[ -n "$uuid" ]] || fail "无法识别 ESP"
find_entry() {
    awk -v id="$uuid" '/^Boot[0-9a-fA-F]{4}\* Warden Live[[:space:]]/ && index(tolower($0),tolower(id)) &&
        index(tolower($0), "\\efi\\warden\\wardenx64.efi") {print substr($1,5,4)}'
}
entry=$(find_entry <<<"$state")
if [[ -n "$entry" && ! "$entry" =~ ^[0-9a-fA-F]{4}$ ]]; then fail "检测到重复的 Warden 入口"; fi
case "$action" in
    status)
        echo "Warden=${entry:-未注册} BootCurrent=$current BootNext=${next:-无} BootOrder=$order"
        exit 0
        ;;
    trial|default)
        [[ -s "$esp/EFI/warden/wardenx64.efi" && -s "$esp/EFI/warden/menu.dat" &&
           -s "$esp/EFI/systemd/systemd-bootx64.efi" ]] || fail "未安装完整的引导文件"
        [[ -z "$next" ]] || fail "已有一次性启动请求，保留原设置"
        [[ $(od -An -tu1 -j4 -N1 /sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c | tr -d ' ') == 0 ]] || fail "未确认 Secure Boot 关闭"
        ;;
    restore)
        [[ -n "$entry" ]] || exit 0
        if [[ "$next" == "$entry" ]]; then efibootmgr -q -N; fi
        ;;
    *) fail "warden-boot [status|trial|default|restore]" ;;
esac
if [[ "$action" == trial ]]; then
    if [[ -z "$entry" ]]; then
        if grep -qE '^Boot[[:xdigit:]]{4}.? Warden Live[[:space:]]' <<<"$state"; then
            fail "已有不同的同名固件条目"
        fi
        disk=$(lsblk -ndo PKNAME "$device")
        part=$(lsblk -ndo PARTN "$device")
        [[ -b "/dev/$disk" && "$part" =~ ^[0-9]+$ ]] || fail "无法确认 ESP 所在磁盘"
        efibootmgr -q -C -d "/dev/$disk" -p "$part" -L 'Warden Live' -l '\EFI\warden\wardenx64.efi'
        entry=$(efibootmgr | find_entry)
        [[ "$entry" =~ ^[0-9a-fA-F]{4}$ ]] || fail "无法核对新入口"
    fi
    efibootmgr -q -n "$entry"
    [[ $(efibootmgr | awk '/^BootOrder:/ {print $2}') == "$order" ]] || fail "固件改变了原有启动顺序"
else
    base=$(tr ',' '\n' <<<"$order" | awk -v entry="$entry" '$0 != entry' | paste -sd, -)
    [[ -n "$base" ]] || fail "没有备用引导"
    if [[ "$action" == default ]]; then
        [[ -n "$entry" && "$current" == "$entry" ]] || fail "请先通过 Warden 试启动"
        base="$entry,$base"
    fi
    if [[ "$base" != "$order" ]]; then efibootmgr -q -o "$base"; fi
fi
efibootmgr | grep -E '^Boot(Order|Current|Next):'
