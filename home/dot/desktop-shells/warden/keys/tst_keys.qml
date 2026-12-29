import QtQuick
import QtTest
import "Modals"

Rectangle {
    width: 1200
    height: 900
    color: "#f4f4fa"
    Panel { id: panel; anchors.fill: parent }
    SignalSpy { id: closed; target: panel; signalName: "closeRequested" }

    TestCase {
        name: "Keys"
        when: windowShown
        function test_search() {
            compare(panel.Screen.devicePixelRatio, @SCALE@)
            compare(panel.Screen.width, @SCALE@ === 1 ? 2560 : 1755)
            compare(panel.Screen.height, @SCALE@ === 1 ? 1440 : 1097)
            const title = "示例面板"
            const longTitle = "示例长标题".repeat(15) + "末尾标记"
            const rows = [
                {key: "Mod+Slash", desc: title, action: "demo"},
                {key: "Mod+Slash", desc: title, action: "demo"},
                {key: "Mod+Shift+Slash", desc: title, action: "demo"},
                {key: "Mod+Ctrl+Shift+XF86AudioLowerVolume", desc: longTitle, action: "volume"},
                {key: "Mod+Slash", desc: "隐藏项", hideOnOverlay: true}
            ]
            for (let i = 0; i < 48; ++i)
                rows.push({key: "Alt+F" + (i + 1), desc: "演示命令 " + i, action: "demo" + i})
            panel.rawBinds = {Demo: rows}
            panel.focusSearch()
            tryCompare(panel.searchField, "activeFocus", true)
            function search(query, count) {
                panel.searchField.text = query
                tryCompare(panel, "activeSearchQuery", query)
                compare(panel.dataModel.totalCount, count, query)
            }
            search("示例面板", 1)
            compare(panel.dataModel.byCategory.Demo.subcats._root[0].allKeys.length, 2)
            search("Super+Slash", 1)
            search("末尾标记 shift+ctrl+mod+xf86audiolowervolume", 1)
            search("隐藏项", 0)
            search("无匹配", 0)
            panel.wardenMode = false
            search("Mod+/", 0)
            panel.wardenMode = true
            const expected = "@STATE@" === "after" ? 1 : 0
            search("示例 Mod+/", expected)
            waitForRendering(panel)
            grabImage(panel).save("@PREVIEW@.png")
            search("Shift+Mod+/", expected)
            if (expected)
                compare(panel.dataModel.byCategory.Demo.subcats._root[0].allKeys, ["Mod+Shift+Slash"])
            search("Mod+Alt+/", 0)
            search("", 50)
            tryVerify(() => panel.activeFlickable.contentHeight > panel.activeFlickable.height)
            keyClick(Qt.Key_Down)
            compare(panel.activeFlickable.contentY, 60)
            keyClick(Qt.Key_Up)
            compare(panel.activeFlickable.contentY, 0)
            compare(panel.searchField.activeFocus, true)
            panel.parent.width = 560
            tryCompare(panel, "width", 560)
            search("末尾标记", 1)
            function findLabel(item) {
                if (item.text === longTitle)
                    return item
                for (const child of item.children) {
                    const found = findLabel(child)
                    if (found)
                        return found
                }
                return null
            }
            waitForRendering(panel)
            const label = findLabel(panel)
            verify(label !== null)
            verify(label.truncated || label.width < label.implicitWidth)
            grabImage(panel).save("@PREVIEW@-narrow.png")
            compare(panel.dataModel.byCategory.Demo.subcats._root[0].label, longTitle)
            keyClick(Qt.Key_Escape)
            compare(closed.count, 1)
        }
    }
}
