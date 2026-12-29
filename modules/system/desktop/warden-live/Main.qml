import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Controls.impl

Rectangle {
    id: root
    color: "#151318"
    property date now: new Date()
    readonly property int hour: now.getHours()
    readonly property string phase: hour < 5 || hour >= 20 ? "Night" : hour < 8 ? "Dawn" : hour < 17 ? "Noon" : "Sunset"
    readonly property var tones: ({
        Dawn:   ["#221915", "#f5eeec", "#4d3730", "#d4c6c1", "#f1bfaf", "#412319", "#ffb4ab"],
        Noon:   ["#fafcfb", "#1e3831", "#d2e3de", "#46655d", "#357463", "#fdfefe", "#b3261e"],
        Sunset: ["#fcfbfa", "#38231e", "#e3d4d2", "#654b46", "#744035", "#fefdfd", "#b3261e"],
        Night:  ["#151318", "#eae3ef", "#26232b", "#afa9b4", "#cec0ec", "#453a5f", "#ffb4ab"]
    })[phase]
    readonly property color panel: tones[0]
    readonly property color ink: tones[1]
    readonly property color field: tones[2]
    readonly property color muted: tones[3]
    readonly property color accent: tones[4]
    readonly property color accentInk: tones[5]
    readonly property color errorInk: tones[6]
    readonly property color skyInk: phase === "Noon" || phase === "Dawn" ? "#171324" : "#ffffff"
    readonly property bool tall: width / height < 1.14
    readonly property real unit: Math.min(width / (tall ? 820 : 1480), height / (tall ? 1210 : 1000))
    property bool manual: userModel.rowCount() === 0
    property bool pending: false
    property string errorText: ""
    property string powerAction: ""

    function resetInput() {
        secret.clear()
        errorText = ""
        if (manual && !account.text) account.forceActiveFocus()
        else secret.forceActiveFocus()
    }
    function submit() {
        const user = manual ? account.text.trim() : users.currentText
        if (pending || !user || session.count === 0 || session.currentIndex < 0 || powerAction) return
        pending = true
        errorText = ""
        sddm.login(user, secret.text, session.currentIndex)
        secret.clear()
    }
    Connections {
        target: sddm
        function onLoginFailed() {
            root.pending = false
            root.resetInput()
            root.errorText = "登录失败，请重试"
        }
        function onLoginSucceeded() { secret.clear() }
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    Component.onCompleted: resetInput()
    Landscape { anchors.fill: parent; phase: root.phase; centeredClock: root.tall }

    // 登录卡片按屏幕高度缩放，文字直接绘制曲线，小图标按最终尺寸栅格化。
    component Glyph: IconImage {
        sourceSize.width: Math.ceil(width * root.unit)
        sourceSize.height: Math.ceil(height * root.unit)
    }
    function labelFamily(value) {
        return /[一-鿿]/.test(value) ? "Sarasa UI SC" : "Maple Mono NF"
    }
    component LabelText: Text {
        renderType: Text.CurveRendering
        color: root.ink
        font.family: root.labelFamily(text)
        font.pixelSize: 23
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    component Action: Button {
        id: action
        property string glyph
        property color surface: root.field
        property color foreground: root.ink
        property string hint: text
        property real maximumLabelWidth: Infinity
        Accessible.name: hint
        implicitHeight: 62
        implicitWidth: Math.max(62, body.implicitWidth + 40)
        hoverEnabled: true
        opacity: enabled ? 1 : 0.55
        background: Rectangle {
            radius: action.down ? 17 : action.height / 2
            color: action.down ? root.accent : action.hovered ? Qt.tint(action.surface, "#229b8dc5") : action.surface
            border.color: action.foreground
            border.width: action.visualFocus ? 3 : 0
        }
        contentItem: Item {
            Row {
                id: body
                anchors.centerIn: parent
                spacing: 12
                Glyph {
                    visible: action.glyph !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(action.height * 0.44); height: width
                    source: visible ? "assets/" + action.glyph + ".svg" : ""
                    color: action.down ? root.accentInk : action.foreground
                }
                LabelText {
                    text: action.text
                    width: Math.min(implicitWidth, action.maximumLabelWidth)
                    visible: text.length > 0
                    color: action.down ? root.accentInk : action.foreground
                    font.pixelSize: 21
                }
            }
        }
        ToolTip.visible: hovered && !text && hint && !down
        ToolTip.text: hint
        ToolTip.delay: 550
    }
    component Choice: ComboBox {
        id: choice
        property bool heading: false
        property string glyph
        implicitHeight: 62
        enabled: !root.pending && count > 0
        onPressedChanged: if (pressed && heading) secret.clear()
        font.family: root.labelFamily(displayText)
        font.pixelSize: heading ? 42 : 22
        font.weight: heading ? Font.DemiBold : Font.Medium
        textRole: "name"
        leftPadding: glyph ? 56 : 16
        rightPadding: count > 1 ? 48 : 16
        background: Rectangle {
            color: choice.hovered && choice.count > 1 ? root.field : choice.heading ? "transparent" : root.panel
            radius: height / 2
            border.color: root.accent
            border.width: choice.visualFocus ? 3 : 0
            Glyph {
                visible: choice.glyph !== ""
                source: visible ? "assets/" + choice.glyph + ".svg" : ""
                color: root.ink
                x: 18; anchors.verticalCenter: parent.verticalCenter
                width: 27; height: 27
            }
        }
        contentItem: LabelText {
            text: choice.displayText
            horizontalAlignment: Text.AlignHCenter
            font: choice.font
        }
        indicator: Glyph {
            visible: choice.count > 1
            source: "assets/down.svg"
            color: root.ink
            x: choice.width - 40; y: (choice.height - height) / 2
            width: 21; height: 21
        }
        delegate: ItemDelegate {
            required property int index
            width: choice.popup.width - 16
            height: 60
            contentItem: LabelText {
                text: choice.textAt(index)
                leftPadding: 14
                color: choice.highlightedIndex === index ? root.accentInk : root.ink
            }
            background: Rectangle {
                radius: 19
                color: choice.highlightedIndex === index ? root.accent : "transparent"
            }
        }
        popup: Popup {
            x: choice.heading ? (choice.width - width) / 2 : 0
            y: choice.heading ? choice.height + 6 : -height - 8
            width: choice.heading ? 406 : Math.max(choice.width, 310)
            height: Math.min(256, 16 + choice.count * 60)
            padding: 8
            background: Rectangle { color: root.field; radius: 26 }
            contentItem: ListView {
                clip: true
                model: choice.delegateModel
                currentIndex: choice.highlightedIndex
                ScrollIndicator.vertical: ScrollIndicator {}
            }
        }
        onActivated: root.resetInput()
    }

    Item {
        id: canvas
        width: root.width / root.unit; height: root.height / root.unit
        scale: root.unit
        transformOrigin: Item.TopLeft
        enabled: !root.pending && !root.powerAction

        Row {
            x: 52; y: 44; spacing: 12
            Image { source: "assets/snowflake.svg"; width: 46; height: 46; sourceSize.width: Math.ceil(width * root.unit) }
            LabelText {
                text: "Warden"; color: root.skyInk; font.weight: Font.DemiBold
                font.pixelSize: 27; height: 46
            }
        }
        Column {
            x: root.tall ? (canvas.width - width) / 2 : canvas.width * 0.23 - width / 2
            y: root.tall ? 115 : 130
            spacing: 0
            LabelText {
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.skyInk
                text: Qt.formatDate(root.now, "M月d日") + "   " + Qt.locale("zh_CN").dayName(root.now.getDay())
                font.pixelSize: 27; font.weight: Font.Medium
            }
            LabelText {
                color: root.skyInk
                text: Qt.formatTime(root.now, "hh:mm")
                font.pixelSize: 150; font.weight: Font.DemiBold
                font.letterSpacing: -6
            }
        }

        Rectangle {
            id: card
            x: root.tall ? (canvas.width - width) / 2 : canvas.width * 0.753 - width / 2
            y: (canvas.height - height) / 2 + (root.tall ? 100 : 0)
            width: 500; height: 592
            topLeftRadius: 150; topRightRadius: 64
            bottomLeftRadius: 64; bottomRightRadius: 150
            color: root.panel
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 47; width: 202; height: 202
                Glyph { anchors.fill: parent; source: "assets/flower.svg"; color: root.accent }
                Image {
                    anchors.fill: parent
                    source: "assets/fox.svg"
                    sourceSize.width: Math.ceil(width * root.unit)
                    visible: face.status !== Image.Ready
                }
                Image {
                    id: face
                    anchors.centerIn: parent
                    width: 126; height: 126
                    fillMode: Image.PreserveAspectCrop; clip: true
                    sourceSize: Qt.size(320, 320)
                    source: !root.manual && users.currentValue && !String(users.currentValue).endsWith("/faces/.face.icon")
                            ? users.currentValue : ""
                }
                Glyph {
                    visible: face.status === Image.Ready
                    anchors.centerIn: parent
                    width: 128; height: 128
                    source: "assets/corners.svg"; color: root.accent
                }
            }
            Choice {
                id: users
                anchors.horizontalCenter: parent.horizontalCenter
                y: 260; width: Math.min(370, Math.max(156, contentItem.implicitWidth + 76)); height: 70
                visible: !root.manual
                heading: true
                model: userModel
                currentIndex: count ? Math.max(0, Math.min(count - 1, userModel.lastIndex)) : -1
                valueRole: "icon"
                Accessible.name: "用户"
            }
            TextField {
                id: account
                font.family: "Sarasa UI SC"
                renderType: TextInput.CurveRendering
                visible: root.manual
                x: 52; y: 260; width: 396; height: 70
                placeholderText: "用户名"
                color: root.ink; placeholderTextColor: root.muted
                font.pixelSize: 24; leftPadding: 30; rightPadding: 20
                background: Rectangle {
                    color: root.field; radius: height / 2
                    border.width: account.activeFocus ? 3 : 0
                    border.color: root.accent
                }
                onAccepted: secret.forceActiveFocus()
                onTextEdited: { secret.clear(); root.errorText = "" }
            }
            Row {
                x: 50; y: 362; spacing: 12
                TextField {
                    id: secret
                    font.family: "Sarasa UI SC"
                    renderType: TextInput.CurveRendering
                    width: 310; height: 78
                    echoMode: TextInput.Password
                    passwordMaskDelay: 0
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhHiddenText
                    color: root.ink; placeholderTextColor: root.muted
                    selectionColor: root.accent; selectedTextColor: root.accentInk
                    placeholderText: "密码"
                    font.pixelSize: 24
                    leftPadding: 72; rightPadding: 24
                    background: Rectangle {
                        radius: height / 2
                        color: root.field
                        border.width: secret.activeFocus ? 3 : 0
                        border.color: root.accent
                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 26; width: 24; height: 24
                            source: "assets/lock.svg"
                            color: secret.activeFocus ? root.accent : root.muted
                        }
                    }
                    onTextEdited: root.errorText = ""
                    onAccepted: root.submit()
                    Keys.onEscapePressed: root.resetInput()
                }
                Action {
                    width: 78; height: 78
                    glyph: "enter"; hint: "登录"
                    surface: root.accent; foreground: root.accentInk
                    enabled: session.count > 0 && session.currentIndex >= 0 && (root.manual ? account.text.trim() : users.currentText) !== ""
                    onClicked: root.submit()
                }
            }
            LabelText {
                y: 448; width: 396; height: 38
                anchors.horizontalCenter: parent.horizontalCenter
                horizontalAlignment: Text.AlignHCenter
                color: root.errorText && text === root.errorText ? root.errorInk : root.muted
                font.pixelSize: 20
                text: session.count === 0 || session.currentIndex < 0 ? "没有可用会话" : root.pending ? "正在登录…"
                    : root.errorText || (keyboard && keyboard.capsLock ? "大写锁定已开启" : "")
            }
            Action {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 489; height: 56
                surface: root.panel; foreground: root.muted
                text: root.manual ? "返回用户列表" : "其他用户"
                glyph: "users"
                visible: users.count > 0
                onClicked: {
                    account.clear()
                    root.manual = !root.manual
                    root.resetInput()
                }
            }
        }
        Row {
            x: 48; y: canvas.height - 101; spacing: 10
            Choice {
                id: session
                width: Math.max(145, Math.min(274, session.contentItem.implicitWidth + 108))
                glyph: currentText.toLowerCase().includes("niri") ? "niri" : ""
                model: sessionModel
                currentIndex: count ? Math.max(0, Math.min(count - 1, sessionModel.lastIndex)) : -1
                Accessible.name: "会话"
            }
            Action {
                glyph: "keyboard"; surface: root.panel
                // 最窄画布为 820，需同时容纳最长会话名和右侧三个按钮。
                maximumLabelWidth: root.tall ? 112 : 280
                visible: keyboard && keyboard.layouts && keyboard.layouts.length > 0
                text: visible && keyboard.currentLayout >= 0 && keyboard.currentLayout < keyboard.layouts.length
                      ? keyboard.layouts[keyboard.currentLayout].shortName.toUpperCase() : ""
                onClicked: {
                    if (keyboard.layouts.length > 1)
                        keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length
                    root.resetInput()
                }
            }
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 48
            y: canvas.height - 101; spacing: 10
            Action { visible: sddm.canSuspend; glyph: "sleep"; hint: "睡眠"; surface: root.panel; onClicked: root.confirm(hint) }
            Action { visible: sddm.canReboot; glyph: "restart"; hint: "重新启动"; surface: root.panel; onClicked: root.confirm(hint) }
            Action { visible: sddm.canPowerOff; glyph: "power"; hint: "关机"; surface: root.panel; onClicked: root.confirm(hint) }
        }
    }

    function confirm(action) {
        secret.clear()
        powerAction = action
        dismiss.forceActiveFocus()
    }
    function cancel() {
        powerAction = ""
        resetInput()
    }
    Rectangle {
        visible: root.powerAction !== ""
        anchors.fill: parent
        color: "#800f1015"
        MouseArea { anchors.fill: parent; onClicked: root.cancel() }
        Rectangle {
            anchors.centerIn: parent
            scale: root.unit
            width: 480; height: 250; radius: 60
            color: root.panel
            LabelText {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 50; font.pixelSize: 30; text: "确认" + root.powerAction + "？"
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 135; spacing: 16
                Action { id: dismiss; text: "取消"; width: 150; onClicked: root.cancel(); Keys.onEscapePressed: root.cancel() }
                Action {
                    text: root.powerAction; surface: root.accent; foreground: root.accentInk; width: 150
                    Keys.onEscapePressed: root.cancel()
                    onClicked: {
                        const selected = root.powerAction
                        root.cancel()
                        if (selected === "睡眠" && sddm.canSuspend) sddm.suspend()
                        else if (selected === "重新启动" && sddm.canReboot) sddm.reboot()
                        else if (selected === "关机" && sddm.canPowerOff) sddm.powerOff()
                    }
                }
            }
        }
    }
}
