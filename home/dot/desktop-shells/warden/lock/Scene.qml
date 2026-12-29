import QtQuick
import "WidgetPlacement.js" as Placement

Item {
    id: host
    width: sample.width
    height: sample.height
    property string screenName: "fixture"
    property string backgroundKey: "wall"
    property bool lockScreen: true
    property bool greeterPreview: sample.greeter
    property bool demoMode: false
    property real edgeInset: Theme.spacingXL * 2
    property var autoPositions: ({})
    property var repeater: items
    function itemOfType(type) { return type === "lockAuth" ? reserve : null }
    function contentColor(mode, custom) {
        return mode === "custom" ? custom : mode === "primary" ? Theme.primary : Theme.lockScreenContentColor
    }
    // 测试时从当前 DMS 引入原有定位函数。
    // POSITION_FUNCTIONS

    function place() {
        const luma = sample.luma
        autoPositions = placeClocks(luma, sample.cols, sample.rows)
    }

    Image {
        anchors.fill: parent
        source: sample.wall
        fillMode: Image.PreserveAspectCrop
        visible: source !== ""
    }
    Rectangle { anchors.fill: parent; color: "white"; visible: !sample.wall }
    Rectangle { anchors.fill: parent; color: Theme.screenOffColor; opacity: 0.4 }

    QtObject {
        id: items
        property var widgets: [clock, date, status, reserve, notices, power]
        property int count: widgets.length
        function itemAt(i) { return widgets[i] }
    }

    DesktopClockWidget {
        id: clock
        objectName: "clock"
        property bool automaticPlacement: true
        instanceId: "clock"
        lockScreen: !sample.desktop
        lockHost: sample.desktop ? null : host
        instanceData: ({config: sample.clock})
        width: defaultWidth
        height: defaultHeight
        x: host.stockRect("desktopClock", clock).x
        y: host.stockRect("desktopClock", clock).y
    }
    LockDateWidget {
        id: date
        objectName: "date"
        visible: sample.date
        lockHost: host
        x: host.stockRect("lockDate", date).x
        y: host.stockRect("lockDate", date).y
    }
    LockStatusWidget {
        id: status
        objectName: "status"
        lockHost: host
        instanceData: ({config: {background: sample.panel, showMediaPlayer: sample.media}})
        x: host.stockRect("lockStatus", status).x
        y: host.stockRect("lockStatus", status).y
    }

    // 仅绘制静态占位，留出反馈文字的高度。
    Item {
        id: reserve
        objectName: "reserve"
        width: LockMetrics.notificationCardWidth
        height: 56
        property real bottomOverflow: 36
        x: host.stockRect("lockAuth", reserve).x
        y: host.stockRect("lockAuth", reserve).y
        Rectangle {
            width: parent.height
            height: width
            radius: width / 2
            color: Theme.secondaryContainer
            Image { anchors.centerIn: parent; source: sample.fox; width: 42; height: 42 }
        }
        Rectangle {
            anchors.right: parent.right
            width: LockMetrics.fieldWidth
            height: parent.height
            radius: height / 2
            color: Theme.hostSurface
            DIcon { anchors.centerIn: parent; name: "lock"; size: 24; color: Theme.primary }
        }
    }
    LockNotificationsWidget {
        id: notices
        objectName: "notices"
        lockHost: host
        instanceData: ({config: {mode: sample.mode}})
        width: sample.narrow ? minWidth : defaultWidth
        height: defaultHeight
        x: host.stockRect("lockNotifications", notices).x
        y: host.stockRect("lockNotifications", notices).y
    }
    Rectangle {
        id: power
        objectName: "power"
        visible: sample.power
        width: 56
        height: width
        radius: height / 2
        color: Theme.secondaryContainer
        x: host.stockRect("lockPower", power).x
        y: host.stockRect("lockPower", power).y
        DIcon { anchors.centerIn: parent; name: "power_settings_new"; size: 24; color: Theme.onSecondaryContainer }
    }
}
