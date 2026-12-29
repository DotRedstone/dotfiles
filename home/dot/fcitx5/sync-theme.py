"""批量发布 Matugen 渲染结果，最后只重载一次 Fcitx5 Classic UI。"""

import configparser
from contextlib import closing
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from xml.etree import ElementTree

CLASSIC = {"InputPanel/Background": "panel.svg", "InputPanel/Highlight": "highlight.svg"}
MD3E = {
    "InputPanel/Background": "panel.svg", "InputPanel/Highlight": "selected.svg",
    "InputPanel/PrevPage": "previous.svg", "InputPanel/NextPage": "next.svg",
    "Menu/CheckBox": "check.svg", "Menu/SubMenu": "arrow.svg",
}


def validate(themes, names):
    if set(themes) != set(names):
        raise ValueError("Fcitx5 theme list mismatch")
    for name in names:
        files = themes[name]
        rounded = name in ("fcitx5-dynamic-rounded-light", "fcitx5-dynamic-rounded-dark")
        images = MD3E if rounded and "selected.svg" in files else CLASSIC
        if set(files) != {*images.values(), "theme.conf"} or any("{{" in text for text in files.values()):
            raise ValueError(f"Incomplete Fcitx5 theme: {name}")
        config = configparser.ConfigParser(interpolation=None)
        config.read_string(files["theme.conf"])
        for section, image in images.items():
            if config[section]["Image"] != image:
                raise ValueError(f"Unexpected image in {name}")
            svg = ElementTree.fromstring(files[image])
            if svg.tag != "{http://www.w3.org/2000/svg}svg" or not len(svg):
                raise ValueError(f"Invalid SVG in {name}")


def repaint_panel(busctl):
    local_display = os.environ.get("DISPLAY", "")
    if not local_display.startswith(":"):
        return
    from Xlib import X, Xatom, display, error
    from Xlib.protocol import event

    # Classic UI 重载后保留旧画面，直到下一次输入或 Expose。只重绘当前实例的可见候选框。
    try:
        owner = subprocess.check_output([
            busctl, "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
            "org.freedesktop.DBus", "GetConnectionUnixProcessID", "s", "org.fcitx.Fcitx5",
        ], text=True, timeout=2)
        pid = int(owner.split()[1])
        # 本地 XWayland 退出时禁止 Xlib 回退到 TCP。
        with closing(display.Display("unix/" + local_display)) as server:
            pid_atom = server.intern_atom("_NET_WM_PID", only_if_exists=True)
            if not pid_atom:
                return
            for window in server.screen().root.query_tree().children:
                try:
                    prop = window.get_property(pid_atom, Xatom.CARDINAL, 0, 1)
                    if not prop or prop.format != 32 or list(prop.value) != [pid]:
                        continue
                    if (window.get_wm_class() == ("fcitx", "fcitx")
                            and window.get_wm_name() == "Fcitx5 Input Window"
                            and window.get_attributes().map_state == X.IsViewable):
                        expose = event.Expose(window=window, x=0, y=0, width=1, height=1, count=0)
                        window.send_event(expose, event_mask=X.ExposureMask)
                        # 短命连接立即关闭可能丢掉末尾的 Expose，等待服务器处理完请求。
                        server.sync()
                        return True
                except error.BadWindow:
                    continue
    except (OSError, subprocess.SubprocessError, error.DisplayError,
            error.ConnectionClosedError, error.XError) as exc:
        print(f"Fcitx5 X11 repaint skipped: {exc}", file=sys.stderr)


def follow_portal(busctl, mode):
    # DMS 等待模板钩子结束才更新 color-scheme，不能在钩子内同步等待。
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        try:
            scheme = subprocess.check_output([
                busctl, "--user", "--auto-start=no", "call", "org.freedesktop.portal.Desktop",
                "/org/freedesktop/portal/desktop", "org.freedesktop.portal.Settings", "ReadOne",
                "ss", "org.freedesktop.appearance", "color-scheme",
            ], text=True, timeout=1).strip()
        except (OSError, subprocess.SubprocessError):
            return
        if scheme in ({"v u 1"} if mode == "dark" else {"v u 0", "v u 2"}):
            repaint_panel(busctl)
            return
        time.sleep(0.25)


def publish(busctl, mode, names):
    cache = Path.home() / ".cache/dms"
    base = Path.home() / ".local/share/fcitx5/themes"
    with (cache / "fcitx5-themes.lock").open("a") as lock:
        # 桌面重载和壁纸切换可能重叠。获得锁之后再读取最新配色。
        fcntl.flock(lock, fcntl.LOCK_EX)
        themes = json.loads((cache / "fcitx5-themes.json").read_text())
        validate(themes, names)
        for name in names:
            folder = base / name
            pending = {}
            for filename in sorted(themes[name], key=lambda path: path == "theme.conf"):
                target = folder / filename
                content = themes[name][filename].encode("utf-8")
                if target.is_symlink() or not target.is_file() or target.read_bytes() != content:
                    pending[filename] = content
            if not pending:
                continue
            folder.mkdir(parents=True, exist_ok=True)
            # 先在同一文件系统写完图片和配置，避免候选框读到截断的文件。
            with tempfile.TemporaryDirectory(dir=folder) as staging:
                for filename, content in pending.items():
                    (Path(staging) / filename).write_bytes(content)
                for filename in pending:
                    os.replace(Path(staging) / filename, folder / filename)
        # 明暗切换可能复用同一对文件，仍需刷新 Classic UI，也可重试上一次失败的重载。
        subprocess.run([
            busctl, "--user", "--auto-start=no", "call", "org.fcitx.Fcitx5", "/controller",
            "org.fcitx.Fcitx.Controller1", "ReloadAddonConfig", "s", "classicui",
        ], check=True)
    if repaint_panel(busctl) and mode in ("light", "dark"):
        subprocess.Popen(
            [sys.executable, "-IB", __file__, "--follow", busctl, mode],
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            start_new_session=True,
        )


if __name__ == "__main__":
    if sys.argv[1] == "--follow":
        follow_portal(sys.argv[2], sys.argv[3])
    else:
        publish(sys.argv[1], sys.argv[2], sys.argv[3:])
