pragma ComponentBehavior: Bound
import QtQuick
import "Contrast.js" as Contrast

// 只从 Theme 的基础色和用户偏好派生。不要回读由此文件接管的属性。
QtObject {
    required property var palette
    property string selectionRole: "primary"
    property bool strongLabels: true

    // 与合成器和 DMS 的固定圆角、圆角强度设置一致。
    function corner(dp) {
        return palette.fixedRadius >= 0 ? palette.fixedRadius : Math.round(dp * palette.shapeScale);
    }

    function buttonRadius(width, height, size, pressed, round) {
        const limit = Math.max(0, Math.min(width, height) / 2);
        if (pressed && palette.shapeMorph)
            return Math.min(limit, corner(size <= 40 ? 10 : size <= 56 ? 14 : 18));
        if (round && palette.pillControls)
            return palette.fullRadius(width, height);
        return Math.min(limit, corner(size <= 40 ? 14 : size <= 56 ? 18 : 24));
    }

    // 内外轮廓分开，避免分组列表的每一行都变成独立胶囊。
    readonly property real cornerRadiusM: corner(16)
    readonly property real cornerRadiusL: corner(20)
    readonly property real cornerRadiusLIncreased: corner(24)
    readonly property real windowRadius: corner(30)
    readonly property real groupedListOuterRadius: corner(21)
    readonly property real groupedListInnerRadius: corner(5)
    readonly property real cardRadius: corner(22)
    readonly property real fieldRadius: corner(16)
    readonly property real menuItemRadius: corner(12)
    readonly property real chipRadius: corner(12)
    readonly property real tooltipRadius: corner(10)
    readonly property real switchRestRadius: corner(12)

    // 选中项和轨道各自使用成对的莫奈容器色与前景色。
    function tonal(base, accent, amount) {
        // 旧插件宿主可能仅提供低层容器，不具备完整的壁纸色板。
        if (!base || !accent || !palette.surfaceVariantText)
            return base ?? palette.surfaceContainerLow;
        return Contrast.subtleTint(base, accent, palette.surfaceVariantText, amount);
    }
    // 以同一壁纸的主色为背景着色，各层保留明暗色板的明度顺序。
    readonly property color hostSurface: tonal(palette.surfaceContainerLow, palette.primary, palette.isLightMode ? 0.025 : 0.072)
    readonly property color cardSurface: tonal(palette.surfaceContainerHigh, palette.primary, palette.isLightMode ? 0.046 : 0.115)
    readonly property color controlSurface: tonal(palette.surfaceContainerHighest, palette.secondary, palette.isLightMode ? 0.075 : 0.16)
    readonly property color embeddedSurface: tonal(palette.surfaceContainerHighest, palette.primary, palette.isLightMode ? 0.125 : 0.20)
    readonly property color fieldSurface: palette.chipSurface
    readonly property color selectedContainer: selectionRole === "secondary" ? palette.secondaryContainer
        : selectionRole === "tertiary" ? palette.tertiaryContainer : palette.primaryContainer
    readonly property color selectedText: selectionRole === "secondary" ? palette.onSecondaryContainer
        : selectionRole === "tertiary" ? palette.onTertiaryContainer : palette.onPrimaryContainer
    readonly property real stateLayerHover: 0.10
    readonly property real stateLayerFocus: 0.12
    readonly property real stateLayerPressed: 0.12
    readonly property real stateLayerDrag: 0.16

    // 不改变控件的命中区域，兼容插件给出的固定高度。
    readonly property real sliderHandleWidth: 6
    readonly property real sliderHandleWidthPressed: 4
    readonly property real sliderHandleGap: 5
    readonly property real sliderTrackHeight: 20
    readonly property real switchThumbUnselected: 18
    readonly property real switchOutlineWidth: 1
    readonly property int fontWeightMedium: palette.shiftedFontWeight(strongLabels ? Font.DemiBold : Font.Medium)
    readonly property int iconWeight: strongLabels ? 450 : 400
    readonly property int filledIconWeight: strongLabels ? 550 : 500
}
