# 只在 yr 会话内使用用户态 SSHFS；不注册系统挂载，也不改变调用者的工作目录。
host=$1
session=$(mktemp -d "${XDG_RUNTIME_DIR:?需要图形登录会话}/warden-yr.XXXXXXXX")
# Yazi 会列出父目录，避免将整个用户运行时目录显示在远程标签左侧。
root=$session/$host
mkdir -- "$root"
mounted=false
cleanup() {
    if "$mounted" && ! /run/wrappers/bin/fusermount3 -u "$root"; then
        printf '远程目录仍在使用。关闭占用程序后执行 fusermount3 -u %q\n' "$root" >&2
        return 1
    fi
    # 绝不递归删除可能仍指向远程的目录。
    rmdir -- "$root" "$session"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' HUP TERM

if ! sshfs "$host:${2-}" "$root" -o nodev,nosuid,noexec; then
    printf '未能打开远程目录。可改用 yr --gui %s 或 sftp %s。\n' "$host" "$host" >&2
    exit 1
fi
mounted=true
WARDEN_REMOTE_ROOT="$root" WARDEN_REMOTE_HOST="$host" WARDEN_REMOTE_PATH="${2-}" yazi "$PWD" "$root"
