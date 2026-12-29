import QtQuick
import ".." as Theme

Item {
    id: fixture
    width: 1280
    height: 720
    property int hour: 7
    property bool stress: false

    // 仅提供画面需要的数据与信号，不提供任何后端操作。
    QtObject {
        id: sddm
        readonly property bool canSuspend: true
        readonly property bool canReboot: true
        readonly property bool canPowerOff: true
        signal loginFailed()
        signal loginSucceeded()
    }
    ListModel {
        id: userModel
        property int lastIndex: fixture.stress ? 1 : 0
        ListElement { name: "Mika"; icon: "" }
        ListElement { name: "山湖预览 · Very Long Display Name for Layout"; icon: "" }
    }
    ListModel {
        id: sessionModel
        property int lastIndex: fixture.stress ? 1 : 0
        ListElement { name: "Niri" }
        ListElement { name: "Niri — Preview Session with an Extended Description" }
    }
    QtObject {
        id: keyboard
        readonly property bool capsLock: fixture.stress
        readonly property int currentLayout: 0
        readonly property var layouts: [{shortName: fixture.stress ? "International Layout — Extended" : "us"}]
    }
    Theme.Main {
        id: preview
        anchors.fill: parent
        now: new Date(2026, 10, 28, fixture.hour, 38)
    }
}
