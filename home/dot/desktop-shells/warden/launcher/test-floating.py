"""用无头 Sway 和 wtype 验证浮动启动器。参数为已应用补丁的 DMS UI 目录。"""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time


def run(ui, tmp, style, reduced):
    for module in "Common Widgets DCommon Modals Modules Services assets translations Shaders".split():
        (tmp / module).symlink_to(ui / module)
    shutil.copyfile(Path(__file__).with_name("FloatingShowTest.qml"), tmp / "shell.qml")
    # 不继承桌面套接字、用户配置或应用目录。
    env = dict(PATH=os.environ["PATH"], LANG="C.UTF-8", STYLE=style, REDUCED=reduced,
               QT_QPA_PLATFORM="wayland", QT_QUICK_BACKEND="software", WLR_BACKENDS="headless",
               WLR_HEADLESS_OUTPUTS="2", WLR_RENDERER="pixman", DMS_DISABLE_MATUGEN="1",
               DBUS_SESSION_BUS_ADDRESS=f"unix:path={tmp}/absent", DBUS_SYSTEM_BUS_ADDRESS=f"unix:path={tmp}/absent",
               DMS_EXECUTABLE=shutil.which("false"), DMS_SOCKET=f"{tmp}/absent")
    for key in ("HOME TMPDIR XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME "
                "XDG_RUNTIME_DIR XDG_DATA_DIRS XDG_CONFIG_DIRS").split():
        (tmp / key).mkdir(mode=0o700)
        env[key] = str(tmp / key)
    config = tmp / "sway.conf"
    config.write_text("xwayland disable\noutput HEADLESS-1 mode 1600x1000 scale 1.25\n")
    runtime = Path(env["XDG_RUNTIME_DIR"])
    with subprocess.Popen(["sway", "-c", config], env=env, cwd=tmp) as sway:
        try:
            for _ in range(100):
                display = next((p for p in runtime.glob("wayland-*") if p.is_socket()), None)
                if display and sway.poll() is None:
                    break
                time.sleep(0.05)
            else:
                raise RuntimeError("独立 Sway 未启动")
            env["WAYLAND_DISPLAY"] = str(display)
            result = subprocess.run(["qs", "--no-color", "-p", tmp], env=env, text=True, timeout=30,
                                    cwd=tmp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        finally:
            sway.terminate()
    log = result.stdout
    errors = [line for line in log.splitlines()
              if any(k in line for k in ("FAIL ", "TypeError:", "ReferenceError:", "Binding loop", "SyntaxError:"))]
    if result.returncode or errors or "qml: DONE 0" not in log:
        raise RuntimeError("\n".join(errors) or log[-2000:])
    print(f"PASS {style} reduceMotion={reduced}", flush=True)


if __name__ == "__main__":
    for style in ("spotlight", "full"):
        for reduced in ("1", "0"):
            with tempfile.TemporaryDirectory(dir="/tmp") as tmp:
                run(Path(sys.argv[1]).resolve(strict=True), Path(tmp), style, reduced)
