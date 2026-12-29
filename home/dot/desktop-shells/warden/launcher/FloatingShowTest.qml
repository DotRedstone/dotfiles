//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import qs.Modals.DLauncherV2

ShellRoot {
    id: host
    property int phase: 0
    property int errors: 0
    property int opened: 0
    property string lastInput: ""
    property bool reduced: Quickshell.env("REDUCED") === "1"

    FloatingWindow {
        visible: true
        implicitWidth: 360
        implicitHeight: 100
        TextInput { id: previous; focus: true; anchors.fill: parent }
    }
    DLauncherV2ModalHost {
        id: app
        connected: false
        spotlight: Quickshell.env("STYLE") === "spotlight"
        onSpotlightOpenChanged: if (spotlightOpen) ++host.opened
    }
    Connections {
        target: app.spotlightContent?.searchField ?? null
        function onTextChanged() { host.lastInput = target.text }
    }
    // 先让无头合成器建立虚拟键盘，再送出测试字符。
    Process {
        id: keys
        command: ["wtype", "-k", "Shift_L", "-s", "120", "abc", "-s", "100",
                  "-k", "Escape", "-s", "350", "z", "-s", "50"]
    }
    QtObject {
        id: plugin
        property string received: ""
        function getItems(query) { received = query; return [] }
    }
    function check(ok, label) {
        if (!ok) {
            ++errors
            console.warn("FAIL", label)
        }
    }
    // 沿实际内容树观察浮层，避免只核对时长常量却漏掉仍在运行的动画。
    function spotlightSurface() {
        for (let node = app.spotlightContent; node; node = node.parent)
            if (node.slideOffset !== undefined)
                return node
        return null
    }
    function expectSnap(label) {
        const surface = spotlightSurface()
        check(app.floatingMotionVisible && surface?.opacity === 1 && surface?.slideOffset === 0, label + "-ready")
        app.hide()
        check(surface?.opacity === 0 && surface?.slideOffset === -app._animHeadroom, label + "-exit")
        app.show()
        check(surface?.opacity === 1 && surface?.slideOffset === 0 && app.keyboardActive, label + "-reverse")
        app.hide()
    }
    function flip() {
        const next = Quickshell.screens.find(s => s !== app.effectiveScreen)
        NiriService.currentOutput = next.name
        check(CompositorService.getFocusedScreen() === next, "output")
    }
    function closed() {
        return !app.spotlightOpen && !app.keyboardActive && !app.contentVisible && !app.isClosing
            && !Object.values(ModalManager.currentModalsByScreen).includes(app)
    }
    function expectCancel(label) {
        check(closed() && host.opened === 0, label)
        app.hide()
        host.opened = 0
    }
    Timer {
        interval: 600
        repeat: true
        running: true
        onTriggered: {
            const field = app.spotlightContent?.searchField
            const controller = app.spotlightContent?.controller
            switch (host.phase++) {
            case 0:
                ShellLayout.realScreens = Array.from(Quickshell.screens)
                check(Quickshell.screens.length === 2, "screens")
                CompositorService.isNiri = true
                SettingsData.wardenUiEnabled = true
                SettingsData.motionEffect = SettingsData.AnimationEffect.Standard
                SettingsData.syncComponentAnimationSpeeds = false
                SettingsData.modalAnimationDuration = 250
                SettingsData.reduceMotion = reduced
                SettingsData.rememberLastQuery = false
                SettingsData.rememberLastMode = false
                flip()
                app.showWithQuery("first")
                app.hide()
                break
            case 1:
                expectCancel("hide")
                flip()
                app.toggle()
                app.toggle()
                break
            case 2:
                expectCancel("toggle")
                flip()
                app.toggleWithMode("apps")
                app.toggleWithMode("apps")
                break
            case 3:
                expectCancel("toggleWithMode")
                flip()
                app.toggleWithQuery("old")
                app.toggleWithQuery("new")
                break
            case 4:
                expectCancel("toggleWithQuery")
                flip()
                app.show()
                ModalManager.closeAllModalsExcept(null)
                break
            case 5:
                expectCancel("closeAll")
                flip()
                app.showWithQuery("obsolete")
                app.showWithQuery("latest")
                break
            case 6:
                check(app.spotlightOpen && app.keyboardActive && field?.text === "latest"
                      && controller?.searchQuery === "latest" && host.opened === 1, "latest")
                keys.running = true
                interval = 1100
                break
            case 7:
                check(host.lastInput === "latestabc", "typing")
                check(closed() && previous.text === "z", "escape-and-restore")
                flip()
                app.showWithQuery("=2*(3+4)")
                break
            case 8:
                check(controller?.sections[0]?.id === "wardenQuick"
                    && controller.sections[0].items[0].name === "14", "calculator")
                flip()
                app.show()
                app.hide()
                break
            case 9:
                check(closed(), "move-open-cancel")
                PluginService.availablePlugins = {sample: {loaded: true, name: "Sample", trigger: "="}}
                PluginService.pluginInstances = {sample: plugin}
                PluginService.pluginLauncherComponents = {sample: true}
                app.showWithQuery("=3+4")
                break
            case 10:
                check(controller?.activePluginId === "sample" && plugin.received === "3+4"
                      && controller.sections[0]?.id !== "wardenQuick", "plugin")
                app.hide()
                app.showWithMode("apps")
                break
            case 11:
                check(app.spotlightOpen && app.keyboardActive && controller?.searchMode === "apps", "reopen")
                if (app.spotlight && reduced)
                    expectSnap("reduced")
                else
                    app.hide()
                break
            case 12:
                check(closed(), "cleanup")
                if (app.spotlight) {
                    interval = 500
                    SettingsData.reduceMotion = false
                    SettingsData.modalAnimationDuration = 0
                    flip()
                    app.show()
                    break
                }
                console.warn("DONE", host.errors)
                Qt.quit()
                break
            case 13:
                expectSnap("zero")
                break
            case 14:
                check(closed(), "reverse-cleanup")
                SettingsData.wardenUiEnabled = false
                SettingsData.reduceMotion = true
                app.show()
                break
            case 15:
                const surface = spotlightSurface()
                check(!Theme.warden && surface?.opacity === 1, "upstream-ready")
                app.hide()
                check(surface?.opacity === 1 && surface?.slideOffset === 0, "upstream-exit")
                break
            case 16:
                check(closed(), "upstream-cleanup")
                console.warn("DONE", host.errors)
                Qt.quit()
            }
        }
    }
    Component.onCompleted: {
        DC.Style.theme = Theme
        DC.Style.settings = SettingsData
        DC.I18n.backend = I18n
        DC.Paths.backend = Paths
        DC.Log.backend = Log
    }
}
