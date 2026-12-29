"""DMS 使用专用的 dsearch 实例。只把允许目录中的名字映射成零字节文件。"""

import argparse
import ctypes
import json
import os
import stat
import subprocess
import sys
from pathlib import Path

EXCLUDE = {
    "cache",
    "caches",
    "__pycache__",
    "node_modules",
    "bower_components",
    "vendor",
    "site-packages",
    "build",
    "dist",
    "out",
    "target",
    "venv",
    "bin",
    "obj",
    "secrets",
    "credentials",
}
MAX_DEPTH = 8
LIBC = ctypes.CDLL(None, use_errno=True)


def allowed(path):
    return all(
        name and not name.startswith(".") and name.casefold() not in EXCLUDE and name.isprintable()
        for name in path.split("/")
    )


def open_local(base, path, flags):
    # x86_64 Linux openat2。每次从锚点解析完整路径，拒绝同设备 bind mount 和每级链接。
    no_xdev, no_symlinks, beneath = 0x01, 0x04, 0x08
    how = (ctypes.c_uint64 * 3)(flags | os.O_CLOEXEC, 0, no_xdev | no_symlinks | beneath)
    fd = LIBC.syscall(437, base, os.fsencode(path), ctypes.byref(how), ctypes.sizeof(how))
    if fd < 0:
        raise OSError(ctypes.get_errno(), "path unavailable")
    return fd


def home_fd(home):
    # Warden 的 /home 是本地 Btrfs。未知文件系统或用户目录本身被挂载时拒绝启动。
    parent = os.open(home.parent, os.O_PATH | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        buf = (ctypes.c_long * 32)()
        if LIBC.fstatfs(parent, buf) != 0 or buf[0] != 0x9123683E:
            raise SystemExit("expected a local Btrfs home")
        return open_local(parent, home.name, os.O_PATH | os.O_DIRECTORY)
    finally:
        os.close(parent)


def describe(base, path):
    try:
        fd = open_local(base, path, os.O_PATH)
    except OSError:
        return None
    try:
        info = os.fstat(fd)
        if stat.S_ISDIR(info.st_mode):
            return "dir", info
        if stat.S_ISREG(info.st_mode):
            return "file", info
    finally:
        os.close(fd)


def identity(base, roots, path, expected):
    # 标识只随本次命中返回，不写入索引。点击时从家目录再次进行同样的受限解析。
    if not allowed(path) or not any(path == r or path.startswith(r + "/") for r in roots):
        return None
    result = describe(base, path)
    if not result or result[0] != expected:
        return None
    info = result[1]
    return f"{info.st_dev}:{info.st_ino}:{info.st_ctime_ns}"


def snapshot(base, roots):
    names = {}
    budget = 50000

    def walk(path, depth):
        nonlocal budget
        try:
            fd = open_local(base, path, os.O_RDONLY | os.O_DIRECTORY)
        except OSError:
            return
        try:
            names[path] = "dir"
            if depth == MAX_DEPTH:
                return
            with os.scandir(fd) as entries:
                for entry in entries:
                    budget -= 1
                    if budget < 0:
                        raise SystemExit("directory entry limit exceeded")
                    if not allowed(entry.name):
                        continue
                    child = path + "/" + entry.name
                    entry_info = describe(base, child)
                    if not entry_info:
                        continue
                    entry_type = entry_info[0]
                    if entry_type == "dir":
                        walk(child, depth + 1)
                    elif entry_type == "file":
                        names[child] = "file"
        finally:
            os.close(fd)

    for root in roots:
        walk(root, 0)
    return names


def update(tree, old, new):
    for name, entry_type in sorted(old.items() - new.items(), reverse=True):
        path = tree / name
        if entry_type == "dir":
            path.rmdir()
        else:
            path.unlink()
    for name, entry_type in sorted(new.items() - old.items()):
        path = tree / name
        if entry_type == "dir":
            path.mkdir(parents=True, exist_ok=True)
        else:
            path.touch(exist_ok=False)


def backend(binary, state):
    # 即使上游命令回退到默认配置，也只能选择独立的空 HOME。
    empty = state / "empty"
    env = {
        "HOME": str(empty),
        "XDG_CACHE_HOME": str(empty / "cache"),
        "XDG_CONFIG_HOME": str(empty / "config"),
        "XDG_RUNTIME_DIR": ".",
        "GOMAXPROCS": "2",
    }
    return [binary, "-c", str(state / "config.toml")], {"cwd": state, "env": env}


def serve(base, roots, state, command, options, interval):
    tree = state / "tree"
    tree.mkdir()
    (state / "empty").mkdir()
    names = snapshot(base, roots)
    if not names:
        raise SystemExit("no accessible local directories")
    update(tree, {}, names)
    (state / "config.toml").write_text(f"""
index_path = {json.dumps(str(state / "index"), ensure_ascii=False)}
http_enabled = false
worker_count = 1
index_all_files = true
text_extensions = []
index_xattr_tags = false

[[index_paths]]
path = {json.dumps(str(tree), ensure_ascii=False)}
max_depth = 0
exclude_hidden = true
exclude_dirs = {json.dumps(sorted(EXCLUDE))}
extract_exif = false
extract_xattr_tags = false
watch = false
""")
    process = subprocess.Popen([*command, "serve", "--socket", "--no-watch", "--workers", "1"], **options)
    try:
        while True:
            try:
                raise SystemExit(process.wait(timeout=interval))
            except subprocess.TimeoutExpired:
                current = snapshot(base, roots)
                if current != names:
                    update(tree, names, current)
                    subprocess.run([*command, "index", "sync"], **options, check=True, timeout=10)
                    names = current
    finally:
        process.terminate()
        process.wait(timeout=10)


def client(base, home, roots, state, command, options, args):
    if args == ["version", "--json"]:
        # DMS 只探测一次版本，服务仍在生成首份快照时也要能识别类型过滤。
        subprocess.run([*command, *args], cwd=state.parent, env=options["env"], check=True)
        return
    if not (state / "config.toml").is_file() or not any(
        path.is_socket() for path in state.glob("dsearch-*.sock")
    ):
        raise SystemExit("warden-search is unavailable")
    if len(args) == 4 and args[0] == "verify":
        _, expected, absolute, stamp = args
        path = str(Path(absolute).relative_to(home))
        if identity(base, roots, path, expected) != stamp:
            raise SystemExit("stale result")
        print("ok")
        return
    if len(args) < 3 or args[0] != "search":
        raise SystemExit("unsupported DMS command")
    parser = argparse.ArgumentParser(allow_abbrev=False)
    parser.add_argument("--json", required=True, action="store_true")
    parser.add_argument("-t", choices=["file", "dir", "all"], default="all")
    parser.add_argument("-n", type=int, choices=range(1, 21), default=20)
    parser.add_argument("-e")
    parser.add_argument("--folder")
    parser.add_argument("--sort", choices=["score", "filename", "mtime", "size"], default="score")
    parser.add_argument("--desc", choices=["true", "false"], default="true")
    parser.add_argument("--fuzzy", action="store_true")
    query = parser.parse_args(args[2:])
    tree = state / "tree"
    flags = ["--json", "-t", query.t, "-n", str(query.n), "--sort", query.sort, "--desc=" + query.desc]
    if query.fuzzy:
        flags.append("--fuzzy")
    if query.e:
        flags.append("--ext=" + query.e)
    if query.folder:
        folder = str(Path(query.folder).relative_to(home))
        if not allowed(folder):
            raise SystemExit("invalid folder")
        flags.append("--folder=" + str(tree / folder))
    # 查询独立于参数解析，不能借查询文本更改 --config 或 --root。
    data = subprocess.check_output(
        [*command, "search", *flags, "--", args[1]], **options, timeout=4, stderr=subprocess.DEVNULL
    )
    hits = []
    for hit in json.loads(data)["hits"] or []:
        path = str(Path(hit["id"]).relative_to(tree))
        # 快照可能落后于删除、改名或挂载变化。只返回当前仍然有效的同类型路径。
        expected = "dir" if hit["locations"]["doc_type"].get("dir") else "file"
        stamp = identity(base, roots, path, expected)
        if stamp:
            hit["wardenId"] = stamp
            hit["id"] = str(home / path)
            hits.append(hit)
    print(json.dumps({"hits": hits, "total_hits": len(hits)}))


def main(interval=120):
    binary, directory, policy, mode, *args = sys.argv[1:]
    roots = json.loads(policy)
    if not roots or not all(allowed(r) for r in roots):
        raise SystemExit("explicit local directories required")
    if len(set(roots)) != len(roots) or any(
        child.startswith(parent + "/") for parent in roots for child in roots
    ):
        raise SystemExit("overlapping directories")
    home = Path(directory)
    base = home_fd(home)
    state = Path(os.environ["XDG_RUNTIME_DIR"]) / "warden-search"
    if not state.is_absolute() or state.is_symlink():
        raise SystemExit("invalid runtime directory")
    os.umask(0o077)
    command, options = backend(binary, state)
    if mode == "serve":
        serve(base, roots, state, command, options, interval)
    elif mode == "client":
        client(base, home, roots, state, command, options, args)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        # 避免把路径或查询词写入会话日志。
        raise SystemExit(f"warden-search: {type(error).__name__}") from None
