"""在私有挂载命名空间中验证实际 CLI、索引和 DMS 消费的 JSON。"""

import argparse
import ctypes
import json
import os
import shlex
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import tomllib
from pathlib import Path


def prepare_ui(tmp, ui, env):
    # 只复制受影响的两个 QML 文件，补丁必须匹配当前打包顺序。
    for name in ("Services/DSearchService.qml", "Modals/DLauncherV2/Controller.qml"):
        dest = tmp / name
        dest.parent.mkdir(parents=True)
        shutil.copyfile(ui / name, dest)
    subprocess.run(
        ["patch", "--batch", "--forward", "--fuzz=0", "-d", tmp, "-p1"],
        input=Path("file-actions.patch").read_bytes(),
        check=True,
    )
    # 使用 Nix 生成的受限客户端。独立于真实服务测试，固定查询命中以复现界面缓存。
    config = json.loads(Path("work/checked.json").read_text())
    script = config["clientScript"]
    assert script.count("/home/sample") == 1 and script.count(config["dsearch"]) == 1
    stub = tmp / "backend"
    stub.write_text(
        f"#!{sys.executable}\n"
        + """\
import json, sys
from pathlib import Path
args = sys.argv[3:]
if args == ["version", "--json"]:
    print(json.dumps({"index_schema": 5}))
else:
    assert args[0] == "search" and "--json" in args
    kind = args[args.index("-t") + 1]
    names = json.loads(Path("hits.json").read_text())[kind]
    print(json.dumps({"hits": [{"id": name, "locations": {"doc_type": {kind: [{}]}}} for name in names]}))
"""
    )
    stub.chmod(0o700)
    script = script.replace(config["dsearch"], shlex.quote(str(stub)))
    client = tmp / "dsearch"
    client.write_text(script.replace("/home/sample", shlex.quote(env["HOME"])))
    client.chmod(0o700)
    isolated = {**env, "PATH": str(tmp / "missing"), "WARDEN_DSEARCH": str(client)}

    def run(mode, items=()):
        result = subprocess.check_output(
            [
                shutil.which("setpriv"),
                "--bounding-set=-all",
                shutil.which("node"),
                "check-actions.js",
                ui,
                tmp,
                mode,
            ],
            env=isolated,
            input=json.dumps(items),
            text=True,
            timeout=12,
        )
        return json.loads(result)

    return run


def check_actions(tmp, ui, env, first, second, outside, title, bind):
    actions = prepare_ui(tmp, ui, env)
    state = tmp / "run/warden-search"
    state.mkdir(mode=0o700)
    (state / "config.toml").touch()
    # 套接字路径有长度上限。使用临时目录的描述符，避免依赖工作树路径长度。
    with socket.socket(socket.AF_UNIX) as sock:
        fd = os.open(state, os.O_DIRECTORY)
        try:
            sock.bind(f"/proc/self/fd/{fd}/dsearch-test.sock")
        finally:
            os.close(fd)
    files = [first / title, second / title]

    def mirror(path):
        return str(state / "tree" / path.relative_to(tmp / "home"))

    (state / "hits.json").write_text(json.dumps({"file": list(map(mirror, files)), "dir": [mirror(first)]}))
    items = actions("query")
    saved = {Path(item["data"]["path"]): item for item in items}
    assert set(saved) == {*files, first}
    assert actions("valid", items) == 12
    old = [saved[files[1]]]
    files[1].rename(second / "改名.pdf")
    assert actions("stale", old) == 4
    files[1].touch()
    assert actions("stale", old) == 4
    files[1].unlink()
    assert actions("stale", old) == 4
    (outside / title).touch()
    files[1].symlink_to(outside / title)
    assert actions("stale", old) == 4
    bind(first)
    assert actions("stale", [saved[files[0]], saved[first]]) == 8
    assert not actions("query")
    print("PASS: synthetic backend, isolated PATH, 12 valid actions, 24 stale actions blocked")


def check(tmp, binary, ui):
    home = tmp / "home"
    run = tmp / "run"
    state = run / "warden-search"
    run.mkdir()
    first = home / "课程 A" / "计算机网络"
    second = home / "课程 B"
    outside = home / "外部"
    for path in (first, second, outside):
        path.mkdir(parents=True)
    title = "第一章 复习.pdf"
    for path in (first, second):
        (path / title).write_text("bodyonlytoken")
    (first / "笔记.txt").write_text("bodyonlytoken")
    os.setxattr(first / "笔记.txt", "user.xdg.tags", b"xattronlytoken")
    (outside / "禁止资料.txt").touch()
    for name in (".hidden", "Cache", "node_modules", "build", "secrets", "不可读", "挂载"):
        (first / name).mkdir()
        (first / name / "禁止资料.txt").touch()
    (first / ".隐藏资料").touch()
    (first / "不可读").chmod(0)
    (first / "跳转目录").symlink_to(outside)
    (first / "跳转文件").symlink_to(outside / "禁止资料.txt")
    (home / "跳转").symlink_to(first.parent)
    os.mkfifo(first / "管道")

    # 检验同设备挂载，不能只依赖 st_dev。此进程必须由 unshare -Urm 启动。
    mountpoint = first / "挂载"
    libc = ctypes.CDLL(None, use_errno=True)

    def bind(target):
        if libc.mount(os.fsencode(outside), os.fsencode(target), None, 4096, None) != 0:
            raise OSError(ctypes.get_errno(), "bind mount failed")

    bind(mountpoint)
    roots = ["课程 A", "课程 B"]
    env = {"HOME": str(home), "XDG_RUNTIME_DIR": str(run), "LC_ALL": "C.UTF-8"}
    if ui:
        check_actions(tmp, ui, env, first, second, outside, title, bind)
        return
    # 命名空间中的 root 不能凭 CAP_DAC_OVERRIDE 穿过合成的不可读目录。
    restricted = [shutil.which("setpriv"), "--bounding-set=-all", sys.executable]
    wrapper = [*restricted, "-I", "search.py", binary, str(home)]
    client = [*wrapper, json.dumps(roots), "client"]
    assert json.loads(subprocess.check_output([*client, "version", "--json"], env=env))["index_schema"] == 5
    missing = subprocess.run(
        [*client, "search", "资料", "--json"], env=env, capture_output=True, check=False, timeout=3
    )
    assert b"unavailable" in missing.stderr and not state.exists()
    for bad in ([], [""], ["."], ["/"], ["../home"], [".hidden"], ["Cache"]):
        result = subprocess.run(
            [*wrapper, json.dumps(bad), "serve"], env=env, capture_output=True, check=False, timeout=3
        )
        assert b"explicit local directories required" in result.stderr, result
    for root in ("跳转", "跳转/计算机网络", "课程 A/计算机网络/挂载", "缺失"):
        state.mkdir(mode=0o700)
        result = subprocess.run(
            [*wrapper, json.dumps([root]), "serve"], env=env, capture_output=True, check=False, timeout=3
        )
        assert b"no accessible local directories" in result.stderr, result
        (state / "empty").rmdir()
        (state / "tree").rmdir()
        state.rmdir()

    def query(text, kind, *extra):
        output = subprocess.check_output(
            [
                *client,
                "search",
                text,
                "--json",
                "-n",
                "20",
                "-t",
                kind,
                *extra,
                "--fuzzy",
                "--sort",
                "score",
                "--desc=true",
            ],
            env=env,
            stderr=subprocess.PIPE,
        )
        hits = json.loads(output)["hits"]
        assert all(hit["locations"]["doc_type"][kind] for hit in hits)
        return {Path(hit["id"]) for hit in hits}

    def wait_for(text, kind, expected):
        until = time.monotonic() + 8
        while time.monotonic() < until:
            try:
                if query(text, kind) == expected:
                    return
            except subprocess.CalledProcessError:
                pass
            time.sleep(0.1)
        raise AssertionError((text, query(text, kind), expected))

    state.mkdir(mode=0o700)
    server = subprocess.Popen(
        [
            *restricted,
            "-B",
            "-c",
            "import search, signal, sys; signal.signal(signal.SIGTERM, lambda *_: sys.exit()); search.main(interval=1)",
            binary,
            str(home),
            json.dumps(roots),
            "serve",
        ],
        env=env,
    )
    try:
        wait_for("第一章 复习", "file", {first / title, second / title})
        assert query("计算机网络", "dir") == {first}
        assert not query("计算机网络", "file")
        assert not query("第一章", "dir")
        assert query("第一章", "file", "--folder", str(first)) == {first / title}
        assert not query("第一章", "file", "-e", ".txt")
        for term in ("禁止资料", "跳转", "隐藏资料", "bodyonlytoken", "xattronlytoken", "--config"):
            assert not query(term, "file"), (term, query(term, "file"))
        tree = state / "tree"
        projected = tree / first.relative_to(home)
        assert {p.name for p in projected.iterdir()} == {title, "笔记.txt"}
        assert all(p.stat().st_size == 0 and not p.is_symlink() for p in projected.iterdir())
        assert not os.listxattr(projected / "笔记.txt")
        config = tomllib.loads((state / "config.toml").read_text())
        assert config["worker_count"] == 1 and not config["text_extensions"]
        assert not config["http_enabled"] and not config["index_xattr_tags"]
        cmd = [binary, "-c", str(state / "config.toml"), "index"]
        backend_env = {"HOME": str(state / "empty"), "XDG_RUNTIME_DIR": ".", "GOMAXPROCS": "2"}
        dirs = subprocess.check_output([*cmd, "dirs"], cwd=state, env=backend_env, text=True)
        assert dirs.startswith(str(tree) + " ") and "watch: off, exif: off" in dirs, dirs

        new = first / "第二章 习题.pdf"
        (first / title).rename(new)
        (second / title).unlink()
        assert not query("第一章", "file")
        wait_for("第二章", "file", {new})
        # sync 是异步的，命中可能先于 metastore 的删除事务可见。
        until = time.monotonic() + 5
        while True:
            files = subprocess.check_output([*cmd, "files"], cwd=state, env=backend_env, text=True)
            if title not in files and new.name in files:
                break
            assert time.monotonic() < until, files
            time.sleep(0.1)
        new.unlink()
        new.symlink_to(outside / "禁止资料.txt")
        assert not query("第二章", "file")
        new.unlink()
        new.touch()
        first.rename(first.with_name("改名目录"))
        renamed = first.with_name("改名目录")
        wait_for("改名目录", "dir", {renamed})
        wait_for("第二章", "file", {renamed / new.name})
        bind(renamed)
        assert not query("第二章", "file")
        assert not query("改名目录", "dir")
        assert server.poll() is None
        print("PASS: schema 5, /f, /d, filters, rename, delete, symlinks, bind mounts")
    finally:
        server.terminate()
        server.wait(timeout=5)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("binary", nargs="?")
    mode.add_argument("--ui", type=Path)
    parser.add_argument("--inside", type=Path, help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.binary and not os.access(args.binary, os.X_OK):
        parser.error("缺少可执行的 dsearch，真实服务回归未运行。文件动作可单独使用 --ui 验证。")
    if args.inside:
        if os.getuid() != 0 or Path("/proc/self/uid_map").read_text().split()[-1] != "1":
            raise SystemExit("run using unshare -Urm")
        check(args.inside, args.binary, args.ui)
    else:
        Path("work").mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir="work") as tmp:
            subprocess.run(
                [
                    "unshare",
                    "-Urm",
                    sys.executable,
                    "-I",
                    __file__,
                    *sys.argv[1:],
                    "--inside",
                    Path(tmp).absolute(),
                ],
                check=True,
            )
