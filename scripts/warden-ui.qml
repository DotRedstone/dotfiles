import QtQuick
import qs.DCommon.Common as DC
import qs.DCommon.Widgets as Current
import qs.Widgets as Legacy

// 宿主只提供基础调色板和偏好，控件、Style 与 WardenStyle 均来自实际构建产物。
Item {
    id: root

    width: 600
    height: 600
    property bool active: true
    property real fixedRadius: -1
    property real shapeScale: 1
    property bool shapeMorph: true
    property bool pillControls: true
    property color onPrimaryContainer
    Binding {
        target: root
        property: "onPrimaryContainer"
        value: "white"
    }
    property color primaryContainer: "blue"
    property color secondaryContainer: "green"
    property color tertiaryContainer: "orange"
    property color onSecondaryContainer
    property color onTertiaryContainer
    Binding { target: root; property: "onSecondaryContainer"; value: "white" }
    Binding { target: root; property: "onTertiaryContainer"; value: "black" }
    property alias selectionRole: tokenSet.selectionRole
    property alias strongLabels: tokenSet.strongLabels
    readonly property color selectedText: tokens.selectedText
    property color surfaceContainerLow: "pink"
    property color chipSurface: "silver"
    function fullRadius(w, h) { return Math.min(w, h) / 2; }
    function shiftedFontWeight(w) { return w; }
    readonly property DC.WardenStyle tokens: DC.WardenStyle { id: tokenSet; palette: root }
    readonly property var warden: active ? tokens : null
    Component.onCompleted: DC.Style.theme = root

    readonly property real field: input.cornerRadius
    readonly property real legacyField: oldInput.cornerRadius
    readonly property real custom: overrideInput.cornerRadius
    readonly property real weight: glyph.weight
    readonly property real legacyWeight: oldGlyph.weight
    readonly property real button: action.restRadius
    readonly property real legacyButton: oldAction.restRadius
    readonly property real pressed: action.pressedRadius
    readonly property real legacyPressed: oldAction.pressedRadius
    readonly property color track: slider.trackColor
    readonly property color legacyTrack: oldSlider.trackColor

    Current.DTextField { id: input; width: 160 }
    Legacy.DankTextField { id: oldInput; width: 160 }
    Current.DTextField { id: overrideInput; cornerRadius: 7; width: 160 }
    Current.DIcon { id: glyph }
    Legacy.DankIcon { id: oldGlyph }
    Current.DButton { id: action; width: 150; height: 40 }
    Legacy.DankButton { id: oldAction; width: 150; height: 40 }
    Current.DSlider { id: slider; width: 240 }
    Legacy.DankSlider { id: oldSlider; width: 240 }
    Current.DToggle {}
    Legacy.DankToggle {}
    Current.DTabBar { width: 300 }
    Current.DFilterChips { width: 300 }
    Current.DCard { width: 200; height: 100 }
}
