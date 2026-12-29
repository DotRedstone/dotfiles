import QtQuick
import qs.DCommon.Common
import qs.Modals.DLauncherV2
import qs.Modals.DLauncherV2.Components

Rectangle {
    id: preview
    width: LauncherMetrics.spotlightWidth
    height: launcher.implicitHeight
    color: Style.surfaceContainer
    property bool warden: true
    property int closed: 0
    function attemptUserCancel() { closed++ }
    readonly property real modalY: LauncherMetrics.spotlightY(screenHeight, 0, 0)
    required property real screenHeight
    readonly property bool spotlightOpen: true
    property WardenStyle tokens: WardenStyle { palette: Style }
    property QtObject theme: QtObject {
        property var warden: preview.warden ? preview.tokens : null
        property color selectedContainer: warden ? warden.selectedContainer : Style.secondaryContainer
        property color onSelectedContainer
        property Binding ink: Binding { target: preview.theme; property: "onSelectedContainer"; value: preview.warden ? preview.tokens.selectedText : Style.onSecondaryContainer }
    }
    Component.onCompleted: { Style.theme = theme; launcher._focusSearch() }
    SpotlightLauncherContent {
        id: launcher
        width: parent.width
        parentModal: preview
        resizeAnimated: false
    }
}
