import QtQuick
import QtQuick.Controls.impl

Item {
    id: lake
    required property string phase
    property bool centeredClock: false
    clip: true
    Image {
        id: scene
        anchors.centerIn: parent
        width: Math.max(lake.width, lake.height * 16 / 9)
        height: width * 9 / 16
        source: "assets/" + lake.phase + ".svg"
        sourceSize.width: Math.min(width, 3840)
        cache: false

        // 使用原稿的 1000 单位画布。短动画之间保留静止期，避免登录页持续重绘。
        IconImage {
            id: clouds
            source: "assets/clouds.svg"
            color: lake.phase === "Sunset" ? "#ffe6e6" : "#fffcf5"
            visible: lake.phase !== "Night"
            // 窄屏时亮云和流星会经过居中的白色时钟。
            opacity: lake.centeredClock && lake.phase === "Sunset" ? 0.20 : 1
            width: scene.height * 0.420; height: scene.height * 0.280
            x: scene.width / 2 - scene.height * 0.225
            y: scene.height * 0.075
            transform: Translate {
                SequentialAnimation on x {
                    running: clouds.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: scene.height * 0.014; duration: 3400; easing.type: Easing.InOutSine }
                    PauseAnimation { duration: 18000 }
                    NumberAnimation { to: 0; duration: 3400; easing.type: Easing.InOutSine }
                    PauseAnimation { duration: 18000 }
                }
            }
        }
        IconImage {
            source: "assets/water.svg"
            width: scene.height * 0.512; height: scene.height * 0.156
            x: scene.width / 2 - scene.height * 0.490
            y: scene.height * 0.736
            color: lake.phase === "Sunset" ? "#ffe6e6" : "#fff8ef"
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                NumberAnimation { from: 1; to: 0.42; duration: 1150; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 1150; easing.type: Easing.InOutSine }
                PauseAnimation { duration: 16600 }
            }
        }
        Image {
            id: meteor
            source: "assets/meteor.svg"
            width: parent.height * 0.148
            height: parent.height * 0.108
            property real flight: 0
            x: parent.width / 2 - parent.height * (0.018 + flight * 0.16)
            y: parent.height * (0.13 + flight * 0.11)
            opacity: Math.sin(flight * Math.PI) * (lake.centeredClock ? 0.38 : 1)
            visible: lake.phase === "Night"
            SequentialAnimation on flight {
                running: meteor.visible
                loops: Animation.Infinite
                NumberAnimation { from: 0; to: 1; duration: 1250; easing.type: Easing.OutQuad }
                PauseAnimation { duration: 17500 }
            }
        }
    }
}
