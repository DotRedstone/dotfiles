import QtQuick
import qs.Modules.Plugins
import qs.DCommon.Widgets

// 模拟 DMS 的设置宿主。loadValue 和 saveValue 由上游 QmlUtils.findSettings 查找。
Column {
    id: root

    width: 248
    spacing: 8
    property bool pluginService: true
    property var stored: ({ alerts: true, volume: 40, name: "Desk", mode: "on", accent: "red" })
    property int writes: 0
    property string longLabel: "DesktopMonitorWithAnExtremelyLongUnbrokenLabel"
    property alias volume: volume.value
    property alias alerts: alerts.value
    property alias nameValue: nameInput.value
    readonly property bool titleFits: popup.children[0].children[0].x + popup.children[0].children[0].width
        <= popup.children[0].children[1].x
    readonly property bool labelsFit: [volume, nameInput, accent, entries].every(row =>
        row.children[0].paintedWidth <= row.width + 1)
    readonly property real chipsWidth: chips.children[0].width
    readonly property real naturalWidth: chips.singleRowWidth

    function loadValue(key, fallback) {
        return stored[key] ?? fallback;
    }

    function saveValue(key, value) {
        stored[key] = value;
        writes++;
    }

    function reload() {
        stored = { alerts: false, volume: 75, name: "Laptop", mode: "off", accent: "blue" };
        alerts.loadValue();
        volume.loadValue();
        nameInput.loadValue();
        accent.loadValue();
        selection.loadValue();
    }

    PopoutComponent {
        id: popup
        width: parent.width
        headerText: root.longLabel
        headerActions: Item { width: 96; height: 42 }
    }

    ToggleSetting {
        id: alerts
        settingKey: "alerts"
        label: root.longLabel
        description: "通知"
    }

    SliderSetting {
        id: volume
        settingKey: "volume"
        label: root.longLabel
    }

    StringSetting {
        id: nameInput
        settingKey: "name"
        label: root.longLabel
    }

    ColorSetting {
        id: accent
        settingKey: "accent"
        label: root.longLabel
    }

    property alias mode: selection.value
    readonly property bool stacked: selection.children[1].compactMode
    readonly property int entryCount: entries.items.length

    function selectEmpty() {
        selection.children[1].valueChanged("默认");
    }

    function focusRemove() { return focusNamedButton(entries); }

    function focusNamedButton(parent) {
        for (const child of parent.children) {
            if (child.Accessible.name === "Remove") {
                child.forceActiveFocus();
                return true;
            }
            if (focusNamedButton(child))
                return true;
        }
        return false;
    }

    SelectionSetting {
        id: selection
        settingKey: "mode"
        label: root.longLabel
        options: [{label: "默认", value: ""}, {label: "启用", value: "on"}, {label: "关闭", value: "off"}]
    }

    ListSetting {
        id: entries
        settingKey: "entries"
        label: root.longLabel
        defaultValue: [root.longLabel]
    }

    DFilterChips {
        id: chips
        width: parent.width
        model: [root.longLabel, "短标签"]
    }

    DTabBar {
        width: parent.width
        model: [{text: root.longLabel}, {text: "设置"}]
    }
}
