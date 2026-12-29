"""在临时 HOME 中用合成响应验证已安装版本的双屏热力图补丁。"""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


PATCH = Path(__file__).resolve().parents[1] / "home/dot/desktop-shells/warden/githubHeatmapRevive-2.1.0.patch"
PLUGIN = Path.home() / ".config/dms/plugins/githubHeatmapRevive"
HOST = """//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common as DC

ShellRoot {
    id: test
    Item { id: area }
    property var first
    property var second
    property int updates: 0
    property int phase: 0
    readonly property string pid: "testHeatmap"

    Connections {
        target: SettingsData
        function onPluginSettingsChanged() { test.updates++ }
    }
    Timer {
        id: interrupt
        interval: 80
        onTriggered: {
            if (test.phase === 3) SettingsData.setPluginSetting(test.pid, "startDay", "Monday")
            else test.first.destroy()
        }
    }
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            const a = test.first, b = test.second
            if (test.phase === 0) {
                SettingsData.setPluginSetting(test.pid, "username", "example")
                SettingsData.setPluginSetting(test.pid, "showNotifications", false)
                const c = Qt.createComponent("HeatMapWidget.qml")
                test.first = c.createObject(area)
                test.second = c.createObject(area)
                test.first.pluginId = test.second.pluginId = test.pid
                test.first.horizontalBarPill.createObject(area)
                test.second.verticalBarPill.createObject(area)
                test.phase++
                return
            }
            if (!b.initialized || b.isError || b.isLoading || !b.lastRefreshTime || b.pendingKey) return
            if (test.phase === 4) {
                console.warn("SURVIVOR", b.totalContributions, b.readShared("isSyncing", true))
                Qt.quit()
                return
            }
            if (a.isLoading || a.pendingKey || a.isError) return
            console.warn("PAIR", test.phase, a.totalContributions, b.totalContributions, test.updates)
            test.updates = 0
            test.phase++
            a.lastRefreshTime = b.lastRefreshTime = null
            a.isManualRefresh = true
            a.refreshHeatmap()
            b.refreshHeatmap()
            if (test.phase >= 3) interrupt.start()
        }
    }
    Component.onCompleted: {
        DC.Style.theme = Theme
        DC.Style.settings = SettingsData
        DC.I18n.backend = I18n
        DC.Paths.backend = Paths
        DC.Log.backend = Log
    }
}
"""
# 首次请求失败，切换周起始日后返回不同的总数，便于检测旧响应覆盖。
FAKE = """    function buildScript(name, day) {
        return 'echo ' + day + ' >> "$HOME/queries"; sleep 0.24; '
             + 'if [ "$(wc -l < "$HOME/queries")" = 1 ]; then exit 7; fi; '
             + 'cat "$HOME/' + day + '"'
    }
"""


def run(tmp):
    ui = Path(shutil.which("dms")).resolve().parents[1] / "share/quickshell/dms"
    for part in "Common DCommon Modules Services Widgets Modals assets translations Shaders".split():
        (tmp / part).symlink_to(ui / part)
    src = tmp / "HeatMapWidget.qml"
    src.write_bytes(subprocess.check_output(["git", "-C", PLUGIN, "show", "HEAD:" + src.name]))
    subprocess.run(["git", "apply", PATCH], cwd=tmp, check=True)
    subprocess.run(["git", "apply", "--check", "-R", PATCH], cwd=tmp, check=True)
    text = src.read_text()
    text = text[:text.index("    function buildScript(")] + FAKE + text[text.index("    // Bash process"):]
    assert "curl " not in text
    src.write_text(text.replace('"notify-send"', '"true"'))
    (tmp / "shell.qml").write_text(HOST)
    env = dict(os.environ, NIRI_SOCKET="", DMS_SOCKET="", QT_QPA_PLATFORM="wayland",
               DBUS_SESSION_BUS_ADDRESS=f"unix:path={tmp}/absent",
               WAYLAND_DISPLAY=os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
    for key in "HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME XDG_RUNTIME_DIR".split():
        (tmp / key).mkdir(mode=0o700)
        env[key] = str(tmp / key)
    day = dict(date="03/08", weekday=1, count=5, level=2, color="#40c463")
    for name, total in (("Sunday", 42), ("Monday", 43)):
        sample = dict(total=total, contributions=[day] * 7, gridData=[[day] * 7] * 53)
        (tmp / "HOME" / name).write_text(json.dumps(sample))
    result = subprocess.run(["qs", "--no-color", "-p", tmp], env=env, text=True, timeout=16,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True)
    requests = (tmp / "HOME/queries").read_text().splitlines()
    assert requests == ["Sunday"] * 4 + ["Monday"] * 3, requests
    for expected in ("PAIR 1 42 42 ", "PAIR 2 42 42 3", "PAIR 3 43 43 ", "SURVIVOR 43 false"):
        assert expected in result.stdout, expected
    print("PASS 双屏请求合并、失败重试、缓存复用、周起始日切换和移除请求发起屏")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        run(Path(directory))
