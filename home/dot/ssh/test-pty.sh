#!/usr/bin/env bash
# 在独立网络、挂载和 PID 命名空间运行，任一隔离步骤失败就退出。
set -euo pipefail
cd "$(dirname "$0")"
gen=$(realpath "${1:?请指定 Home Manager generation}")
sway=$(command -v sway) || { echo "PATH 中需要 sway-unwrapped" >&2; exit 1; }
sway=$(realpath "$sway")
[[ $gen == /nix/store/* && $sway == /nix/store/* ]]

# 变量在挂载命名空间内展开。
# shellcheck disable=SC2016
exec env -i HOME=/tmp/tester XDG_RUNTIME_DIR=/tmp/runtime LANG=C.UTF-8 SHELL=/bin/sh \
  PATH="$gen/home-path/bin:/run/current-system/sw/bin:/usr/bin:/bin" \
  timeout -k 2 45 unshare --user --map-root-user --net --mount --propagation private \
  --pid --fork --kill-child --mount-proc bash -euc '
    mount -t tmpfs -o mode=700 tmpfs /tmp
    mkdir -m 700 /tmp/tester /tmp/runtime /tmp/bin
    cp ../ghostty/config /tmp/ghostty.conf
    cp ../zellij/config.kdl.template /tmp/zellij.template
    cp ../desktop-shells/warden/ssh/launcher.patch /tmp/
    grep -E "^[[:space:]]*(Match exec|SetEnv) " "$1/home-files/.ssh/config" > /tmp/rules
    cd /tmp

    # 让 getpwuid、PTY 和登录记账也使用临时资源，不依赖宿主的用户数据库。
    for dir in /home /run/nscd /run/user /run/dbus /var/log; do
      mount -t tmpfs tmpfs "$dir"
    done
    touch utmp
    mount --bind /tmp/utmp /run/utmp
    mount -t devpts -o newinstance,ptmxmode=0666,mode=0620 devpts /dev/pts
    mount --bind /dev/pts/ptmx /dev/ptmx
    echo "tester:*:1000:1000::/tmp/tester:/bin/sh" > passwd
    echo "tester:x:1000:" > group
    mount --bind /tmp/passwd /etc/passwd
    mount --bind /tmp/group /etc/group
    ip link set lo up
    export SWAY="$2"
    exec unshare --user --map-user=1000 --map-group=1000 --fork bash -seu
  ' bash "$gen" "$sway" <<'SANDBOX'
set -o pipefail
umask 077
# 只准执行已审查的 Match，排除 Include、个人主机规则和其他命令。
cmp - <(sed 's/^[[:space:]]*//' rules) <<'RULES'
Match exec "test \"$TERM\" = xterm-ghostty"
SetEnv TERM=xterm-256color
RULES
for key in host client; do ssh-keygen -q -t ed25519 -N '' -f "$key"; done
echo "[127.0.0.1]:2222 $(cat host.pub)" > pin
cat > server <<'SERVER'
ListenAddress 127.0.0.1:2222
HostKey /tmp/host
PidFile /tmp/sshd.pid
AuthorizedKeysFile /tmp/client.pub
AuthenticationMethods publickey
DisableForwarding yes
PermitUserRC no
ForceCommand /run/current-system/sw/bin/bash --norc /tmp/probe
SERVER
cat > config <<'CLIENT'
Host demo
  HostName 127.0.0.1
  Port 2222
  User tester
  IdentityFile /tmp/client
  IdentitiesOnly yes
  IdentityAgent none
  BatchMode yes
  StrictHostKeyChecking yes
  UpdateHostKeys no
  UserKnownHostsFile /tmp/pin
  GlobalKnownHostsFile none
CLIENT
cat rules >> config
cat > bin/ssh <<'SSH'
#!/bin/sh
printf '%s %s %s\n' "$TERM" "${ZELLIJ:-none}" "$*" >/tmp/local
exec /run/current-system/sw/bin/ssh -F /tmp/config "$@"
SSH
chmod +x bin/ssh
# 远端只提供通用 terminfo。用实际协商的 TERM 查询，随后抓取原始字节并验证行编辑。
infocmp -x xterm-256color | tic -x -o /tmp/info -
cat > probe <<'PROBE'
set -eu
cd /tmp
export TERMINFO=/tmp/info TERMINFO_DIRS=/tmp/info LC_ALL=C.UTF-8
test -t 0
test -t 1
stty -a | grep -Fq 'erase = ^?'
if /run/current-system/sw/bin/tput kbs > backspace 2>/dev/null; then
  /run/current-system/sw/bin/tput kdch1 > delete-key
  printf '%s ok\n' "$TERM" > status
  mv status remote
else
  test "$?" -eq 3  # tput 未知终端
  printf '%s missing\n' "$TERM" > status
  mv status remote
  exit 0
fi
stty raw -echo
touch ready
dd bs=1 count=12 status=none > bytes
stty sane
touch edit
read -er line
printf '%s' "$line" > status
mv status result
PROBE
# 从补丁提取 DMS 的启动逻辑，跳过历史分支和个人设置。
cat > launch.qml <<'QML'
import QtQuick
import Quickshell
ShellRoot {
    property string terminal: "ghostty"
    property string ssh_command: "ssh"
    property var server_list: [{server:"demo", options:"-p 2222"}]
    Component.onCompleted: executeItem({action:Quickshell.env("ACTION")})
QML
sed -n '/^     function executeItem/,/^         \/\/ Save to history/p; /^+        const command = terminal.trim/,$p' launcher.patch |
  sed -n 's/^[+ ]//p' >> launch.qml
export PATH="/tmp/bin:$PATH" LP_NUM_THREADS=2 LIBGL_ALWAYS_SOFTWARE=1 GDK_BACKEND=wayland GTK_A11Y=none
export WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman GSETTINGS_BACKEND=memory
# 用合成配色满足主题引用，避免配置错误对话框截获输入。
mkdir -p "$HOME/.config/ghostty/themes" "$HOME/.config/zellij"
echo "background = 1a1b1c" > "$HOME/.config/ghostty/themes/Noctalia"
cp ghostty.conf "$HOME/.config/ghostty/config"
echo 'gtk-single-instance = false' >> "$HOME/.config/ghostty/config"
cat > bin/start-fish <<'FISH'
#!/bin/sh
# shellcheck disable=SC2016
exec fish -NPi -c '
  fish_vi_key_bindings
  source "$GHOSTTY_RESOURCES_DIR/shell-integration/fish/vendor_conf.d/ghostty-shell-integration.fish"; or exit 1
  emit fish_prompt
  exec ssh -- demo
'
FISH
chmod +x bin/start-fish
sed -E 's/\{\{colors\.[^}]+\}\}/#789abc/g' zellij.template > "$HOME/.config/zellij/config.kdl"
cat >> "$HOME/.config/zellij/config.kdl" <<'ZELLIJ'
default_shell "/tmp/bin/start-fish"
show_startup_tips false
show_release_notes false
session_serialization false
web_server false
ZELLIJ
wait_for() {
  for _ in {1..80}; do
    if [[ -e $1 ]]; then return; fi
    sleep .05
  done
  echo "timeout: $1" >&2
  exit 1
}
"$(command -v sshd)" -D -e -f /tmp/server >sshd.log 2>&1 &
wait_for sshd.pid
printf 'output * mode 960x640\nxwayland disable\n' > sway.conf
"$SWAY" -c /tmp/sway.conf >sway.log 2>&1 &
export WAYLAND_DISPLAY=wayland-1
wait_for "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"
for mode in fish zellij direct saved override; do
  echo "test $mode"
  rm -f local remote backspace delete-key ready bytes edit result
  expected="none -- demo"
  case "$mode" in
    fish) ghostty -e start-fish >app.log 2>&1 & ;;
    zellij) expected="0 -- demo"; ghostty -e zellij -s sample >app.log 2>&1 & ;;
    direct) ACTION=ssh:demo qs -p /tmp/launch.qml >app.log 2>&1 & ;;
    saved) expected="none -p 2222 -- demo"; ACTION=saved:0 qs -p /tmp/launch.qml >app.log 2>&1 & ;;
    override)
      expected="none -o SetEnv=TERM=xterm-ghostty -- demo"
      ghostty -e ssh -o SetEnv=TERM=xterm-ghostty -- demo >app.log 2>&1 &
      ;;
  esac
  app=$!
  wait_for remote
  cat local remote
  [[ $(<local) == "xterm-ghostty $expected" ]]
  if [[ $mode == override ]]; then
    [[ $(<remote) == 'xterm-ghostty missing' ]]
    break
  fi
  [[ $(<remote) == 'xterm-256color ok' && $(<backspace) == $'\x7f' ]]
  [[ $(<delete-key) == $'\e[3~' ]]
  wait_for ready
  # 等待窗口获得键盘焦点。先测原始字节，再从「中x文」末尾左移，退格删 x，Delete 删「文」。
  sleep .5
  wtype -s 250 -d 60 a -k BackSpace -k Delete 中文
  wait_for edit
  [[ $(<bytes) == $'a\x7f\e[3~中文' ]]
  wtype -s 150 -d 60 中x文 -k Left -k BackSpace -k Delete 国 -k Return
  wait_for result
  [[ $(<result) == 中国 ]]
  echo "PTY: erase=^? BackSpace=7f Delete=1b5b337e UTF-8=中国"
  case "$mode" in
    direct|saved) kill "$app"; wait "$app" || true ;;
    *) wait "$app" ;;
  esac
  sleep .2
done
echo PASS
SANDBOX
