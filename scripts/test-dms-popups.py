"""用独立的无头 Sway 测试双屏通知与概览。需要 sway-unwrapped、wtype 和 qs。

用法为 python3 scripts/test-dms-popups.py result/home-path/share/quickshell/dms。
"""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time


HOST = """//@ pragma UseQApplication
import QtQuick
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import qs.Modules.Notifications.Popup
import qs.Modules.WorkspaceOverlays
ShellRoot {
    id: host
    property int phase: -1
    QtObject {
        id: sample
        property bool isPersistent: true
        property bool removedByLimit: false
        property bool popup: false
        property var notification: ({id: 123, actions: []})
        property string appName: "Example"
        property string summary: "Build completed"
        property string body: "All tests passed."
        property string htmlBody: body
        property string timeStr: "12:00"
        property int urgency: 1
        property var actions: []
        property string appIcon: "application-x-executable"
        property string desktopEntry: ""
        property string image: ""
        property bool hasDisplayImage: false
        property var timer: null
    }
    property var previousWindow
    QtObject {
        id: nextSample
        property bool popup: false
        property bool isPersistent: true
        property bool removedByLimit: false
        property var notification: ({id: 456, actions: []})
        property string appName: "Second"
        property string summary: "Different summary"
        property string body: "A new notification"
        property string htmlBody: body
        property int urgency: NotificationUrgency.Normal
        property var actions: []
        property var timer: null
    }
    NiriOverviewOverlay { id: overview }
    Process {
        id: keys
        command: ["wtype", "-k", "Shift_L", "-s", "50", "-k", "Left", "-s", "150", "abcdefg", "-s", "500", "-k", "Escape"]
    }
    NotificationPopupManager {id: first; modelData: Quickshell.screens[0]}
    NotificationPopupManager {id: second; modelData: Quickshell.screens[1]}
    function windows() {
        return first.popupWindows.length + second.popupWindows.length
    }
    function check(ok, label) {
        if (!ok) {
            console.warn("FAIL", label)
            Qt.quit()
        }
    }
    function show() {
        sample.removedByLimit = false
        NotificationService.visibleNotifications = [sample]
        sample.popup = true
    }
    function dismiss() {
        sample.popup = false
        NotificationService.visibleNotifications = []
    }
    Timer {
        interval: 600
        running: true
        repeat: true
        onTriggered: {
            host.phase++
            switch (host.phase) {
            case 0:
                ShellLayout.realScreens = Array.from(Quickshell.screens)
                SettingsData.notificationFocusedMonitor = false
                SettingsData.notificationAnimationDuration = 200
                SettingsData.reduceMotion = false
                check(ShellLayout.realScreens.length === 2, "screens")
                break
            case 1:
                show()
                check(windows() === 1, "normal")
                const lead = first.popupWindows.length ? first : second
                check(lead.modelData.name === CompositorService.getFocusedScreen().name, "focus")
                break
            case 2:
                check(windows() === 2, "mirrored")
                host.previousWindow = first.popupWindows[0]
                dismiss()
                break
            case 3:
                check(windows() === 0, "exit")
                const spare = first.sparePopup
                check(spare && spare === host.previousWindow && !spare.visible && !spare.notificationData
                    && !spare.exitSnapshot && !spare.notificationId && !spare.surfaceReady, "empty")
                NotificationService.visibleNotifications = [nextSample]
                nextSample.popup = true
                break
            case 4:
                const active = first.popupWindows[0]
                check(windows() === 2 && active === host.previousWindow && active.notificationData === nextSample
                    && active.notificationId === "456" && active.surfaceReady && active.presentationProgress === 1, "reuse")
                sample.popup = true
                sample.popup = false
                check(!active.exiting, "old signal")
                nextSample.actions = [{text: "Action"}]
                nextSample.popup = false
                break
            case 5:
                check(!first.sparePopup && !second.sparePopup && windows() === 0, "actions")
                show()
                break
            case 6:
                check(windows() === 2, "after action")
                first.popupWindows[0].descriptionExpanded = true
                second.spareExpiry.interval = 100
                dismiss()
                break
            case 7:
                check(!first.sparePopup && !second.sparePopup && windows() === 0, "expanded or expired")
                second.spareExpiry.interval = 20000
                break
            case 8:
                check(windows() === 0, "clean")
                show()
                dismiss()
                break
            case 9:
                check(windows() === 0, "withdrawn")
                sample.urgency = NotificationUrgency.Critical
                show()
                check(windows() === 2, "urgent")
                dismiss()
                break
            case 10:
                sample.urgency = NotificationUrgency.Normal
                SettingsData.reduceMotion = true
                show()
                check(windows() === 2, "reduced")
                dismiss()
                break
            case 11:
                SettingsData.reduceMotion = false
                SettingsData.notificationFocusedMonitor = true
                show()
                check(windows() === 1, "focused")
                break
            case 12:
                check(windows() === 1, "single")
                dismiss()
                break
            case 13:
                SettingsData.notificationFocusedMonitor = false
                sample.timer = brief
                show()
                check(windows() === 2, "short")
                dismiss()
                break
            case 14:
                check(windows() === 0, "clean")
                SettingsData.niriOverviewLauncherStyle = "full"
                NiriService.currentOutput = Quickshell.screens[0].name
                NiriService.inOverview = true
                break
            case 15:
            case 19:
                keys.running = true
                break
            case 17:
                check(!overview.searchActive, "escape")
                NiriService.currentOutput = Quickshell.screens[1].name
                break
            case 18:
                SettingsData.niriOverviewLauncherStyle = "spotlight"
                break
            case 21:
                check(!overview.searchActive, "escape")
                NiriService.inOverview = false
                break
            case 22:
                console.warn("PASS popup")
                Qt.quit()
            }
        }
    }
    Timer { id: brief; interval: 50 }
    Component.onCompleted: {
        DC.Style.theme = Theme
        DC.Style.settings = SettingsData
        DC.I18n.backend = I18n
        DC.Paths.backend = Paths
        DC.Log.backend = Log
    }
}
"""


def prepare(ui, tmp):
    for module in "Common Widgets DCommon Modals assets translations Shaders".split():
        (tmp / module).symlink_to(ui / module)
    for directory in ("Modules", "Services"):
        shutil.copytree(ui / directory, tmp / directory)
    # 合成对象不持有真实的 D-Bus Notification，只放宽副本中的队列类型。
    service = tmp / "Services/NotificationService.qml"
    queue = "property list<NotifWrapper> visibleNotifications"
    text = service.read_text()
    assert queue in text
    service.chmod(0o600)
    service.write_text(text.replace(queue, "property var visibleNotifications"))
    overlay = tmp / "Modules/WorkspaceOverlays/NiriOverviewOverlay.qml"
    observer = "function onTextChanged() {"
    text = overlay.read_text()
    assert text.count(observer) == 1
    overlay.chmod(0o600)
    overlay.write_text(text.replace(observer, observer + """
        if (overlayWindow.launcherContent?.searchField?.text === "abcdefg")
            console.warn("INPUT", overlayWindow.useSpotlightStyle, overlayWindow.screen.name)
    """))
    (tmp / "shell.qml").write_text(HOST)


def run(tmp):
    env = dict(os.environ, NIRI_SOCKET="", DMS_SOCKET="", QT_QPA_PLATFORM="wayland",
               WLR_BACKENDS="headless", WLR_HEADLESS_OUTPUTS="2", WLR_RENDERER="pixman",
               DBUS_SESSION_BUS_ADDRESS=f"unix:path={tmp}/absent")
    for key in "HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME XDG_RUNTIME_DIR".split():
        (tmp / key).mkdir(mode=0o700)
        env[key] = str(tmp / key)
    for key in ("WAYLAND_DISPLAY", "WAYLAND_SOCKET", "DISPLAY", "SWAYSOCK", "I3SOCK"):
        env.pop(key, None)
    config = tmp / "sway.conf"
    config.write_text("xwayland disable\noutput HEADLESS-1 mode 1600x1000 scale 1.25\n")
    # 只向新建的私有 Wayland socket 发送按键，禁止回退到用户会话。
    runtime = Path(env["XDG_RUNTIME_DIR"])
    with subprocess.Popen(["sway", "-c", config], env=env) as sway:
        try:
            for _ in range(100):
                display = next((p for p in runtime.glob("wayland-*") if p.is_socket()), None)
                if display and sway.poll() is None:
                    break
                time.sleep(0.05)
            else:
                raise RuntimeError("独立 Sway 未启动")
            env["WAYLAND_DISPLAY"] = str(display)
            result = subprocess.run(["qs", "--no-color", "-p", tmp], env=env, text=True, timeout=35,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True)
        finally:
            sway.terminate()
    log = result.stdout
    failures = [line for line in log.splitlines() if any(k in line for k in ("FAIL ", "TypeError:", "ReferenceError:"))]
    assert not failures, failures
    assert "PASS popup" in log
    inputs = [line.split("INPUT ")[1] for line in log.splitlines() if "qml: INPUT " in line]
    assert len(inputs) == 2 and inputs[0].startswith("false ") and inputs[1].startswith("true "), inputs
    assert inputs[0].split()[1] != inputs[1].split()[1], inputs
    print("PASS 空窗口复用和回收、双屏通知、撤回、紧急和短通知、减弱动效、焦点屏、两种概览搜索与退出")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        prepare(Path(sys.argv[1]).resolve(), root)
        run(root)
