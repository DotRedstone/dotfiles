pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs.Common
import qs.Modules.Settings.Widgets
import qs.Services

SettingsGroup {
    id: root

    required property bool active
    readonly property bool online: BatteryService.isPluggedIn
    property string mode: ""
    property bool ready: false
    visible: BatteryService.batteryAvailable

    function request(action) {
        if (job.running)
            return;
        job.command = ["/run/current-system/sw/bin/warden-charge", action];
        job.running = true;
    }

    // 展开时回读，插拔后等待固件完成切换。面板关闭时不轮询。
    property Timer refresh: Timer {
        interval: 1700
        onTriggered: {
            if (root.active)
                root.request("status");
        }
    }
    onOnlineChanged: {
        if (ready && active)
            refresh.restart();
    }
    onActiveChanged: {
        if (!ready)
            return;
        if (active)
            request("status");
        else
            refresh.stop();
    }
    Component.onCompleted: {
        ready = true;
        if (active)
            request("status");
    }

    property Process job: Process {
        stdout: StdioCollector {
            onStreamFinished: root.mode = text.trim()
        }
        onExited: exitCode => {
            if (exitCode !== 0) {
                root.mode = "";
                if (root.job.command[1] !== "status")
                    ToastService.showError("充电模式切换失败", "请重新打开电池面板核对状态");
            }
        }
    }

    SettingsToggleRow {
        iconName: "battery_charging_full"
        text: "临时充满"
        description: {
            if (root.job.running)
                return "正在核对充电模式…";
            if (root.mode === "full")
                return "允许充至 100% · 拔电或重启后恢复养护";
            if (root.mode === "protect")
                return root.online ? "电池养护 · 上限 80%" : "电池养护 · 接电后可临时充满";
            return "无法读取充电模式";
        }
        checked: root.mode === "full"
        enabled: root.online && (root.mode === "protect" || root.mode === "full")
        toggling: root.job.running
        onToggled: value => root.request(value ? "full" : "protect")
    }
}
