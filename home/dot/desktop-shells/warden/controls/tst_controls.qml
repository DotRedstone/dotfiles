import QtQuick
import QtTest
import qs.Common
import qs.Services
import qs.Modules.ControlCenter
import qs.Modules.ControlCenter.Widgets
import qs.Modules.ControlCenter.Components
import "qs/DCommon/Common/Contrast.js" as Contrast

Item {
    id: root
    width: 640
    height: 580

    property int expandedCount: 0
    property bool bare: false
    readonly property real gap: CcMetrics.gridGap
    readonly property real row: CcMetrics.tileHeight
    readonly property real half: SettingsData.controlCenterColumns / 2
    function componentForWidget(widget) {
        return ({bluetooth: bt, doNotDisturb: dnd, nightMode: night, audioOutput: audio,
                 quickTiles: group, wardenMedia: media})[widget.id] ?? quick
    }
    function getWidgetForId(id) { return null }
    Component.onCompleted: SettingsData.controlCenterWidgets = Qt.binding(() => [
        {id: "bluetooth", w: half, wardenTile: true}, {id: "doNotDisturb", w: half, wardenTile: true},
        {id: "nightMode", w: half, wardenTile: true}, {id: "audioOutput", w: half},
        {id: "quickTiles", w: 2, instanceId: "demo", background: !bare},
        {id: "one", group: "demo"}, {id: "two", group: "demo"},
        {id: "wardenMedia", w: half * 2 - 2, h: 3}
    ])
    Component {
        id: quick
        CcTile {
            objectName: "quickMember"
            iconName: widgetData.id
            tooltips: false
            onClicked: active = !active
        }
    }
    Component { id: bt; BluetoothTile {} }
    Component { id: dnd; DndTile {} }
    Component { id: night; NightModeTile {} }
    Component { id: audio; AudioDeviceTile {} }
    Component { id: group; QuickTilesGroup {} }
    Component {
        id: media
        Rectangle {
            property var widgetData
            property var widgetDef
            property var host
            property bool live
            property bool interactive
            property real columns
            property real rows
            property bool compact
            radius: Theme.cornerRadiusL
            color: Theme.ccPillInactiveBg
            Text {
                anchors.centerIn: parent
                color: Theme.surfaceText
                text: MprisController.activePlayer ? "Playing" : "Idle"
            }
        }
    }

    Rectangle {
        id: panel
        color: Theme.hostSurface
        width: grid.width + 32
        height: grid.height + 32
        CcTileGrid {
            id: grid
            x: 16
            y: 16
            width: CcMetrics.sheetWidthFor(columns) - 2 * CcMetrics.sheetPadding
            model: root
            bandMoving: expandedSection !== ""
            onExpandClicked: widgetData => {
                root.expandedCount++
                expandedSection = widgetData.id
                bandHeight = root.row + root.gap
            }
            Rectangle {
                visible: grid.bandHeight > 0
                y: grid.bandY + root.gap
                width: grid.width
                height: Math.max(0, grid.bandHeight - root.gap)
                color: Theme.ccPillInactiveBg
                radius: CcMetrics.tallTileRadius
                Text { anchors.centerIn: parent; text: "Devices"; color: Theme.surfaceText }
            }
        }
    }

    TestCase {
        name: "Controls"
        when: windowShown
        function slot(i) { return grid.children.find(c => c.index === i && c.tileItem) }
        function tile(i) { return slot(i).tileItem }
        function snapshot(name) {
            waitForRendering(panel, 100)
            // QtTest.grabImage 在分数缩放时按逻辑尺寸裁切，只用于左上角采样。
            let saved = false
            verify(panel.grabToImage(result => {
                saved = result.saveToFile(OUTPUT_PATH + "/" + name + ".png")
            }))
            tryVerify(() => saved, 1000)
        }
        function init() {
            SettingsData.reduceMotion = true
            Theme.fixedRadius = -1
            Theme.radiusStrength = 50
            Theme.wardenEnabled = true
            Theme.preferences.focusRingColor = Theme.primary
            Theme.preferences.focusRingWidth = 1.5
            Theme.pillControls = true
            Theme.shapeMorph = true
            SettingsData.controlCenterColumns = 6
            grid.bandHeight = 0
            grid.expandedSection = ""
            grid.live = true
            root.bare = false
            grid.editMode = false
            BluetoothService.adapter.enabled = false
            SessionData.doNotDisturb = false
            NightModeService.nightModeEnabled = false
            AudioService.sink.audio.muted = false
            AudioService.source.audio.muted = false
            MprisController.activePlayer = null
            root.expandedCount = 0
            root.forceActiveFocus()
            mouseMove(root, 2, 2)
            tryCompare(tile(5), "height", root.row)
            tryCompare(grid, "animateLayout", true)
        }
        function test_layout_data() { return [{tag: "six", cols: 6}, {tag: "eight", cols: 8}] }
        function test_layout(data) {
            SettingsData.controlCenterColumns = data.cols
            compare(tile(5).height, root.row)
            const first = tile(0)
            const icon = findChild(first, "tileIconBox")
            const y = slot(2).y
            compare(first.bodyRadius, root.row / 2)
            mouseClick(icon)
            verify(first.active)
            compare(first.bodyRadius, 18)
            compare(root.expandedCount, 0)
            root.forceActiveFocus()
            keyClick(Qt.Key_Tab)
            verify(first.activeFocus)
            keyClick(Qt.Key_Return)
            compare(root.expandedCount, 1)
            compare(grid.expandedIndex, 0)
            compare(slot(2).y, y + grid.bandHeight)
            mouseMove(tile(2), 20, 20)
            mouseMove(panel, 4, 4)
            snapshot(data.tag + "-idle")
            grid.bandHeight = 0
            grid.expandedSection = ""
            MprisController.activePlayer = {playing: true}
            tryCompare(tile(5), "height", 3 * root.row + 2 * root.gap)
            const toggle = findChild(tile(1), "tileIconBox")
            tile(1).forceActiveFocus(Qt.TabFocusReason)
            keyClick(Qt.Key_Tab)
            verify(toggle.activeFocus)
            keyClick(Qt.Key_Space)
            verify(tile(1).active)
            compare(root.expandedCount, 1)
            compare(tile(1).bodyRadius, 18)
            mousePress(tile(2))
            compare(tile(2).bodyRadius, Theme.cornerRadiusM)
            verify(toggle.activeFocus)
            snapshot(data.tag + "-playing")
            mouseRelease(tile(2))
            verify(tile(2).active)
            compare(tile(2).bodyRadius, 18)
            mouseClick(findChild(tile(3), "tileIconBox"))
            verify(!tile(3).active)
            compare(tile(3).bodyRadius, CcMetrics.pillRadius(tile(3).width, root.row))
            const member = tile(4).others()[0]
            const chip = findChild(member, "quickMember")
            verify(chip.small && chip.compact && !chip.bare)
            compare(chip.bodyRadius, CcMetrics.pillRadius(chip.width, chip.bodyHeight))
            compare(chip.height, CcMetrics.iconBoxSize)
            verify(chip.acceptsInput)
            if (chip.active)
                mouseClick(chip)
            mouseClick(chip)
            verify(chip.active)
            root.bare = true
            verify(chip.bare)
            compare(chip.bodyColor.a, 0)
            mouseClick(chip)
            verify(!chip.active)
            root.forceActiveFocus()
            mouseMove(panel, 3, 3)
            snapshot(data.tag + "-bare")
            grid.editMode = true
            MprisController.activePlayer = null
            compare(tile(5).height, 3 * root.row + 2 * root.gap)
        }
        function test_focus_data() {
            return [{tag: "six", cols: 6, index: 1}, {tag: "eight", cols: 8, index: 1},
                    {tag: "bluetooth", cols: 6, index: 0}]
        }
        function test_focus(data) {
            SettingsData.controlCenterColumns = data.cols
            const card = tile(data.index)
            const toggle = findChild(card, "tileIconBox")
            const ring = toggle.children.find(child => child.border !== undefined)
            card.forceActiveFocus(Qt.TabFocusReason)
            keyClick(Qt.Key_Tab)
            verify(toggle.activeFocus && ring.visible && !card.active)
            compare(ring.border.color, Theme.primary)
            keyClick(Qt.Key_Space)
            verify(toggle.activeFocus && ring.visible && card.active)
            snapshot(data.tag + "-focus")
            verify(toggle.activeFocus)
            // 取内开关焦点环左边中点和环外的卡片底色，避开圆角抗锯齿。
            const image = grabImage(panel)
            const point = ring.mapToItem(panel, 0, ring.height / 2)
            const scale = panel.Screen.devicePixelRatio
            const x = Math.floor((point.x + 0.75) * scale)
            const y = Math.floor(point.y * scale)
            const ink = image.pixel(x, y)
            const bg = image.pixel(Math.floor((point.x - 2) * scale), y)
            const ratio = Contrast.ratio(ink, bg)
            console.info(data.tag, "activeFocus", toggle.activeFocus, "ring", ink, "body", bg, "ratio", ratio.toFixed(2))
            verify(ratio >= 3)
            compare(ring.border.color, card.contentColor)
            Theme.preferences.focusRingColor = Theme.hostSurface
            compare(ring.border.color, Theme.hostSurface)
            Theme.preferences.focusRingWidth = 0
            compare(ring.border.width, 0)
            root.forceActiveFocus()
            verify(!ring.visible)
        }
        function test_focusWardenOff() {
            Theme.wardenEnabled = false
            const toggle = findChild(tile(1), "tileIconBox")
            toggle.forceActiveFocus(Qt.TabFocusReason)
            keyClick(Qt.Key_Space)
            const ring = toggle.children.find(child => child.border !== undefined)
            verify(toggle.activeFocus && ring.visible && tile(1).active)
            compare(ring.border.color, Theme.primary)
            snapshot("warden-off")
        }
        function test_relayout() {
            // 详情带接管位置时，槽位尺寸直接生效，检查恢复首帧。
            grid.expandedSection = "bluetooth"
            SettingsData.reduceMotion = false
            for (let i = 0; i < 4; ++i) {
                const host = slot(i)
                const item = host.tileItem
                for (const dim of ["width", "height"]) {
                    tryCompare(item, "bodyRadiusReady", true)
                    const size = host[dim]
                    host[dim] = 0
                    compare(item.bodyLaidOut, false)
                    host[dim] = size
                    verify(item.restRadius > 0)
                    compare(item.bodyRadius, item.restRadius)
                    host[dim] = Qt.binding(() => dim === "width" ? host.slot.w : host.slot.h)
                }
            }
            grid.expandedSection = ""
            grid.live = false
            BluetoothService.toggleBluetooth()
            grid.live = true
            const item = tile(0)
            compare(item.bodyRadius, item.restRadius)
            tryCompare(item, "bodyRadiusReady", true)
            BluetoothService.toggleBluetooth()
            verify(item.bodyRadius < item.restRadius)
            tryCompare(item, "bodyRadius", root.row / 2)
        }
        function test_tall() {
            grid.editMode = true
            grid.previewSize(0, {h: 3})
            const first = tile(0)
            tryCompare(first, "expanded", true)
            verify(first.expandedItem && !first.wardenTile && !first.acceptsInput)
            compare(first.bodyRadius, CcMetrics.tallTileRadius)
            grid.editMode = false
            tryCompare(first, "expanded", false)
            verify(first.wardenTile && first.acceptsInput)
        }
        function test_reducedMotion() {
            MprisController.activePlayer = {playing: true}
            compare(tile(5).height, 3 * root.row + 2 * root.gap)
            MprisController.activePlayer = null
            compare(tile(5).height, root.row)
        }
        function test_motion() {
            SettingsData.reduceMotion = false
            MprisController.activePlayer = {playing: true}
            compare(tile(5).height, root.row)
            tryCompare(tile(5), "height", 3 * root.row + 2 * root.gap)
        }
        function test_classic() {
            Theme.pillControls = false
            Theme.shapeMorph = false
            compare(tile(2).bodyRadius, Theme.cornerRadiusL)
            mousePress(tile(2))
            compare(tile(2).bodyRadius, Theme.cornerRadiusL)
            mouseRelease(tile(2))
        }
        function test_wardenOff() {
            Theme.wardenEnabled = false
            compare(tile(0).bodyRadius, Theme.cornerRadiusL)
            BluetoothService.toggleBluetooth()
            compare(tile(0).bodyRadius, root.row / 2)
        }
        function test_audioInput() {
            const audioTile = tile(3)
            audioTile.isInput = true
            compare(audioTile.title, "Microphone")
            const icon = findChild(audioTile, "tileIconBox")
            mouseClick(icon)
            verify(AudioService.source.audio.muted && !AudioService.sink.audio.muted)
            compare(audioTile.bodyRadius, root.row / 2)
            audioTile.isInput = false
        }
        function test_options_data() {
            return [{tag: "fixed-zero", fixed: 0, strength: 50}, {tag: "fixed-ten", fixed: 10, strength: 50},
                    {tag: "zero", fixed: -1, strength: 0}, {tag: "half", fixed: -1, strength: 25}]
        }
        function test_options(data) {
            Theme.fixedRadius = data.fixed
            Theme.radiusStrength = data.strength
            BluetoothService.adapter.enabled = true
            snapshot(data.tag)
            const image = grabImage(panel)
            // 用面板底色比对真实左上角像素，避免仅验证数值绑定。
            const corner = Math.floor(17 * panel.Screen.devicePixelRatio)
            const square = data.fixed === 0 || data.strength === 0
            compare(image.pixel(corner, corner) !== image.pixel(0, 0), square)
            compare(tile(0).bodyRadius, Theme.warden.corner(18))
            for (const i of [1, 2]) {
                compare(tile(i).bodyRadius, CcMetrics.pillRadius(tile(i).width, root.row))
                const point = tile(i).mapToItem(panel, 1, 1)
                const x = Math.floor(point.x * panel.Screen.devicePixelRatio)
                const y = Math.floor(point.y * panel.Screen.devicePixelRatio)
                compare(image.pixel(x, y) !== image.pixel(0, 0), square)
            }
        }
    }
}
