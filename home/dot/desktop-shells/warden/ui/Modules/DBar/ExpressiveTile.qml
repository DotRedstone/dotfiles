pragma ComponentBehavior: Bound
import QtQuick
import qs.Common

// 仅绘制外观。命中区域、焦点和弹窗锚点仍由原组件提供。
Rectangle {
    id: tile
    required property var entry
    readonly property var section: entry.sectionContext
    readonly property string key: entry.itemData?.widgetId ?? ""
    readonly property int index: section.inlineOrder.indexOf(entry.occurrenceOrder)
    readonly property string family: group(key)
    function group(id) {
        switch (id) {
        case "focusedWindow": case "githubHeatmapRevive": return "context";
        case "rclone": case "easytier": case "fcitx5Indicator": return "network";
        case "cpuUsage": case "memUsage": return "resources";
        case "dankKDEConnect": case "clipboardPlus": return "tools";
        case "battery": case "controlCenterButton": return "system";
        default: return "";
        }
    }
    function joins(position) {
        if (!family || index < 0 || position < 0 || position >= section.inlineOrder.length)
            return false;
        const other = section.entryRepeater?.itemAt(section.inlineOrder[position]);
        return !!other && group(other.itemData?.widgetId) === family;
    }
    readonly property bool startJoin: joins(index - 1)
    readonly property bool endJoin: joins(index + 1)
    readonly property var control: entry.widgetItem?.wardenBarPill ?? entry.widgetItem
    // 连体按钮由外层统一绘制状态。分段按钮保留各自的命中反馈。
    readonly property bool ownsState: visible && control?.wardenTileActive !== undefined
        && control.enableBackgroundHover && control.splitOffset === 0
    Binding {
        target: tile.ownsState ? tile.control : null
        property: "wardenTileActive"
        value: true
        restoreMode: Binding.RestoreBindingOrValue
    }
    readonly property bool down: control?.pressed === true
    readonly property bool over: control?.isMouseHovered === true
    readonly property bool motion: !Theme.reduceMotion && !Theme.springMotionDisabled
    property real cap: down ? 9 : key === "notificationButton" || key === "clock" || key === "music" || key === "workspaceSwitcher" || family === "system" ? height / 2 : 12
    readonly property color base: {
        if (key === "clock") return Theme.primary;
        if (key === "notificationButton") return control?.isActive ? Theme.primary : Theme.tertiaryContainer;
        if (key === "workspaceSwitcher" || family === "system")
            return Theme.blend(Theme.surfaceContainerHigh, Theme.primaryContainer, 0.68);
        if (key === "music" || family === "resources")
            return Theme.blend(Theme.surfaceContainerHigh, Theme.secondaryContainer, 0.72);
        return Theme.blend(Theme.surfaceContainerHigh, Theme.primaryContainer, 0.22);
    }
    visible: entry.participates && key !== "spacer" && key !== "separator" && key !== "launcherButton"
    width: entry.width + (startJoin ? 2 : 0) + (endJoin ? 2 : 0)
    x: startJoin ? -2 : 0
    height: Math.min(section.barThickness, section.widgetThickness + 6)
    anchors.verticalCenter: parent.verticalCenter
    topLeftRadius: startJoin ? 4 : cap
    bottomLeftRadius: topLeftRadius
    topRightRadius: endJoin ? 4 : cap
    bottomRightRadius: topRightRadius
    color: Theme.blend(base, key === "clock" ? Theme.onPrimary : Theme.surfaceText, down ? 0.14 : over ? (ownsState ? 0.10 : 0.06) : 0)
    // 仅读取原监控组件的使用率，不创建第二份订阅。
    Loader {
        active: tile.family === "resources"
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(0, parent.width - 22)
        height: 3
        sourceComponent: Rectangle {
            radius: 1.5
            color: Theme.blend(tile.base, Theme.surfaceText, 0.17)
            Rectangle {
                height: parent.height
                radius: 1.5
                width: parent.width * Math.min(1, Math.max(0, (tile.control?.usage || 0) / 100))
                color: tile.key === "cpuUsage" ? Theme.primary : Theme.tertiary
                Behavior on width {
                    enabled: tile.motion
                    NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
                }
            }
        }
    }
    Behavior on cap {
        enabled: tile.motion
        NumberAnimation {
            duration: Theme.expressiveDurations.expressiveFastSpatial
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }
    Behavior on color {
        enabled: tile.motion
        ColorAnimation { duration: 120 }
    }
}
