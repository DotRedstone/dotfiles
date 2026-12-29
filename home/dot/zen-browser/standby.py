"""用临时 Niri 规则准备一次可由快捷键取回的 Zen 窗口。"""

import json
import os
from pathlib import Path
import socket
import sys
import time

runtime = Path(os.environ["XDG_RUNTIME_DIR"]) / "warden-zen"
launcher = runtime / "launch"
ticket = runtime / "window.json"
config = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
include = config / "niri/warden-zen-stage.kdl"
stage = runtime / "stage.kdl"
name = "warden-zen-stage"


def request(message):
    with socket.socket(socket.AF_UNIX) as client:
        client.settimeout(2)
        client.connect(os.environ["NIRI_SOCKET"])
        client.sendall(json.dumps(message).encode() + b"\n")
        response = json.loads(client.makefile().readline())
    if "Err" in response:
        raise RuntimeError(response["Err"])
    return response["Ok"]


def action(kind, **args):
    request({"Action": {kind: args}})


def workspaces():
    return request("Workspaces")["Workspaces"]


def windows():
    return [w for w in request("Windows")["Windows"] if w["app_id"] == "zen-beta"]


def identity(window):
    return [os.environ["NIRI_SOCKET"], window["id"], window["pid"], window["workspace_id"]]


def eligible(window, saved):
    # 用户在概览中使用过、移动过或关闭后新开的窗口均不再接管。
    return identity(window) == saved and window["focus_timestamp"] is None


def forget():
    launcher.unlink(missing_ok=True)
    ticket.unlink(missing_ok=True)


def prepare():
    runtime.mkdir(mode=0o700, exist_ok=True)
    before = windows()
    if launcher.is_symlink() and ticket.exists():
        saved = json.loads(ticket.read_text())
        if any(eligible(w, saved) for w in before):
            return
    forget()
    if any(ws["name"] == name for ws in workspaces()):
        raise RuntimeError("Zen standby workspace already exists")

    # 只在准备期间匹配新窗口，避免以后打开的链接也进入待命工作区。
    if include.is_symlink() and include.readlink() == stage:
        include.unlink()
    stage.write_text(f'''workspace "{name}"
window-rule {{
    match app-id="^zen-beta$"
    open-on-workspace "{name}"
    open-focused false
    on-xdg-activate "ignore"
}}
''')
    include.symlink_to(stage)
    try:
        action("LoadConfigFile", path=None)
        # 加载配置的 IPC 返回早于工作区更新。
        for _ in range(80):
            spare = next((w for w in workspaces() if w["name"] == name), None)
            if spare:
                break
            time.sleep(0.025)
        if not spare or spare["is_focused"]:
            raise RuntimeError("Niri did not load the standby rule")
        # 排在现有工作区后面，避免改变数字快捷键对应的位置。
        action("MoveWorkspaceToIndex", reference={"Name": name}, index=len(workspaces()))
        # 冷启动保留原有会话恢复策略。已经运行时单独申请空白窗口。
        # 不把 Niri 的前台激活令牌转交给已运行的浏览器。
        cmd = ["env", "-u", "XDG_ACTIVATION_TOKEN", "-u", "DESKTOP_STARTUP_ID", "zen"]
        if before:
            cmd += ["--new-window", "about:blank"]
        action("Spawn", command=cmd)
        previous = {w["id"] for w in before}
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            for w in windows():
                if w["id"] not in previous and w["workspace_id"] == spare["id"]:
                    # 已运行的 Zen 会在映射后再次请求焦点，恢复会话也可能继续创建窗口。
                    time.sleep(1.2)
                    if any(eligible(current, identity(w)) for current in windows()):
                        ticket.write_text(json.dumps(identity(w)))
                        launcher.symlink_to(Path(__file__).resolve())
                        print(f"Zen standby ready: window {w['id']}, workspace {spare['id']}")
                    return
            time.sleep(0.05)
        raise RuntimeError("No Zen window appeared on the standby workspace")
    finally:
        include.unlink(missing_ok=True)
        stage.unlink(missing_ok=True)
        action("LoadConfigFile", path=None)


def reveal():
    # 原子领取一次。另一按键或失效的窗口沿用普通启动。
    launcher.unlink()
    saved = json.loads(ticket.read_text())
    ticket.unlink(missing_ok=True)
    window = next((w for w in windows() if eligible(w, saved)), None)
    if window is None:
        return False
    target = next(ws["id"] for ws in workspaces() if ws["is_focused"])
    action("MoveWindowToWorkspace", window_id=window["id"], reference={"Id": target}, focus=False)
    action("FocusWindow", id=window["id"])
    return True


if __name__ == "__main__":
    if sys.argv[1:] == ["prepare"]:
        prepare()
    elif sys.argv[1:] == ["stop"]:
        # 待命窗口可能已经恢复了用户标签页，停用时只释放快捷键。
        forget()
    else:
        try:
            if reveal():
                sys.exit(0)
        except (OSError, RuntimeError, ValueError, StopIteration, KeyError) as error:
            print(error, file=sys.stderr)
        os.execlp("zen", "zen")
