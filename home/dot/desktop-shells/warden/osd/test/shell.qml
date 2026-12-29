import QtQuick
import QtQuick.Window
import Quickshell
import qs.Common
import qs.Modules.OSD
import qs.DCommon.Common as DC

Window {
    visible: true
    width: Number(Quickshell.env("VIEW_WIDTH"))
    height: Number(Quickshell.env("VIEW_HEIGHT"))
    Component.onCompleted: {
        DC.Style.settings = SettingsData
        DC.Style.theme = Theme
        Theme.isLightMode = Quickshell.env("MODE") === "light"
    }

    Rectangle {
        id: preview
        width: 524; height: 400
        anchors.centerIn: parent
        color: Theme.isLightMode ? "#faf8ff" : "#211e28"

        Repeater {
            id: samples
            model: ["volume_mute", "volume_off", "volume_up", "mic_off", "brightness_high", "brightness_low", "volume_up", "brightness_high"]
            OsdLevelRow {
                required property string modelData
                required property int index
                vertical: index >= 6
                x: vertical ? 364 + (index - 6) * 80 : 16
                y: vertical ? 24 : 12 + 64 * index
                width: vertical ? 60 : 320
                height: vertical ? 352 : 56
                sliderSize: vertical ? "m" : "s"
                iconName: modelData
                iconInteractive: !modelData.startsWith("brightness")
                iconBackgroundColor: index === 3 ? Theme.isLightMode ? "#ffdad6" : "#93000a" : Theme.primary
                iconColor: index === 3 ? Theme.isLightMode ? "#410002" : "#ffdad6" : Theme.onPrimary
                fillColor: index === 3 ? Theme.isLightMode ? "#ba1a1a" : "#ffb4ab" : Theme.primary
                endIconName: iconInteractive ? index === 3 ? "graphic_eq" : "speaker" : "monitor"
                endIconLabel: "Synthetic USB Monitor ".repeat(12)
                insetIconName: iconInteractive ? "music_note" : "brightness_high"
                minimum: index === 7 ? 1 : 0
                maximum: index === 2 || index === 6 ? 150 : index === 7 ? 4095 : 100
                value: [0, 62, 150, 80, 100, 0, 125, 4095][index]
                unit: index === 7 ? "" : "%"
            }
        }
    }

    Timer {
        property int step: 0
        property real length: 0
        property var levels: [0, 9, 10, 99, 100, 101, 125, 150]
        running: true; repeat: true; interval: 30
        onTriggered: {
            const row = samples.itemAt(2)
            const tail = row.children[2]
            const slider = row.children[1].children[0]
            if (step === 0) {
                Theme.enabled = false
                if (tail.width !== 40) throw Error("default")
                Theme.enabled = true
                SettingsData.osdAlwaysShowValue = false
                if (tail.width !== 40 || !row.endIconItem.visible) throw Error("device")
                SettingsData.osdAlwaysShowValue = true
                Theme.fontSizeSmall = 12
                if (tail.width !== 40) throw Error("normal")
                Theme.fontSizeSmall = 18
                length = slider.width
            }
            if (step < levels.length) {
                row.value = levels[step++]
                if (slider.width !== length || slider.ratio !== row.value / 150)
                    throw Error("track")
                return
            }
            stop()
            for (let i = 0; i < samples.count; ++i) {
                const item = samples.itemAt(i)
                const label = item.children[2].children[0]
                console.log(label.text, label.width, label.implicitWidth, label.truncated)
                if (label.truncated || label.text !== item.value + item.unit)
                    throw Error("label")
            }
            preview.grabToImage(result => {
                if (result.saveToFile(Quickshell.env("OUTPUT"))) console.log("OSD PASS")
                Qt.quit()
            })
        }
    }
}
