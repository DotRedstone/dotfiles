pragma Singleton

import QtQuick
import qs.DCommon.Common

QtObject {
    id: root

    property QtObject preferences: QtObject {
        property real fixedRadius: root.fixedRadius
        property real radiusStrength: root.radiusStrength
        property color focusRingColor: root.primary
        property real focusRingWidth: 1.5
        property real focusRingOffset: 3
    }
    property bool wardenEnabled: true
    property real fixedRadius: -1
    property real radiusStrength: 50
    property bool shapeMorph: true
    property bool pillControls: true
    property WardenStyle tokens: WardenStyle { palette: Style }
    readonly property var warden: wardenEnabled ? tokens : null
    readonly property real cornerRadiusM: warden?.cornerRadiusM ?? Style.cornerRadiusM
    readonly property real cornerRadiusL: warden?.cornerRadiusL ?? Style.cornerRadiusL
    readonly property real densityStepM: 0
    readonly property real densityStepS: 0
    readonly property real densityStepXS: 0
    readonly property color ccTileActiveBg: Style.primary
    readonly property color ccTileActiveText: Style.onPrimary
    readonly property color ccPillInactiveBg: Style.surfaceContainerHigh
    readonly property color ccIconBoxInactiveBg: Style.surfaceContainerHighest

    readonly property var stateLayerDrag: Style.stateLayerDrag
    function withAlpha(c, alpha) { return Style.withAlpha(c, alpha) }
    function fullRadius(w, h) { return Style.fullRadius(w, h) }
    function scaledRadius(r, limit) { return Style.scaledRadius(r, limit) }
    function foregroundColor(c) { return Style.foregroundColor(c) }

    Component.onCompleted: {
        Style.theme = preferences
        Style.settings = SettingsData
    }
    // 其余尺寸、颜色与动效使用 DCommon 的内置默认值。
    readonly property var cornerRadiusS: Style.cornerRadiusS
    readonly property var cornerRadiusXL: Style.cornerRadiusXL
    readonly property var focusRingOffset: Style.focusRingOffset
    readonly property var spacingXXS: Style.spacingXXS
    readonly property var spacingXS: Style.spacingXS
    readonly property var spacingS: Style.spacingS
    readonly property var spacingM: Style.spacingM
    readonly property var spacingL: Style.spacingL
    readonly property var fontSizeSmall: Style.fontSizeSmall
    readonly property var fontSizeMedium: Style.fontSizeMedium
    readonly property var fontSizeLarge: Style.fontSizeLarge
    readonly property var fontSizeXXLarge: Style.fontSizeXXLarge
    readonly property var fontWeightMedium: Style.fontWeightMedium
    readonly property var outlineMedium: Style.outlineMedium
    readonly property var layerOutlineWidth: Style.layerOutlineWidth
    readonly property var surfaceText: Style.surfaceText
    readonly property var surfaceVariantText: Style.surfaceVariantText
    readonly property var primary: Style.primary
    property color onPrimary
    property Binding primaryInk: Binding {
        target: root
        property: "onPrimary"
        value: Style.onPrimary
    }
    readonly property var onSurface_12: Style.onSurface_12
    readonly property var onSurface_38: Style.onSurface_38
    readonly property var iconSize: Style.iconSize
    readonly property var iconSizeMedium: Style.iconSizeMedium
    readonly property var iconSizeLarge: Style.iconSizeLarge
    readonly property var iconButtonSize: Style.iconButtonSize
    readonly property var minimumTouchTargetSize: Style.minimumTouchTargetSize
    readonly property var buttonHeightXS: Style.buttonHeightXS
    readonly property var listItemHeight: Style.listItemHeight
    readonly property var listItemTwoLineHeight: Style.listItemTwoLineHeight
    readonly property var sliderHandleGap: Style.sliderHandleGap
    readonly property var densityLevel: Style.densityLevel
    readonly property var cardSurface: Style.cardSurface
    readonly property var hostSurface: Style.hostSurface
    readonly property var currentAnimationSpeed: Style.currentAnimationSpeed
    readonly property var expressiveCurves: Style.expressiveCurves
    readonly property var expressiveDurations: Style.expressiveDurations
}
