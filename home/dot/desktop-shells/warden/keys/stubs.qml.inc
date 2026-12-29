    function translateMock(label) { return label }
    property bool wardenMode: true
    readonly property var paletteMock: ({
        warden: wardenMode, windowInset: 16, spacingXXS: 2, spacingXS: 4, spacingS: 8,
        spacingM: 12, spacingL: 16, menuItemHeight: 44, groupedListOuterRadius: 12,
        fontSizeSmall: 14, fontSizeMedium: 16, fontWeightMedium: 500, fontWeight: 400,
        iconSizeMedium: 20, iconSizeLarge: 28, iconSizeSmall: 16, iconButtonSize: 36,
        cornerRadiusFull: 24, outlineWidth: 1, focusRingWidth: 2,
        primary: "navy", onPrimary: "white", primaryHover: "azure", surfaceText: "black",
        secondaryContainer: "lavender", onSecondaryContainer: "navy",
        surfaceContainerHigh: "white", surfaceVariant: "azure", surfaceVariantText: "gray"
    })
    property QtObject mockService: QtObject {
        property var cheatsheet: ({})
        property string modKey: "Super"
        property string modSymbol: "Mod"
        signal cheatsheetLoaded()
        function canExecuteAction() { return false }
    }
    component DListItem: Rectangle {
        property bool firstInGroup
        property bool lastInGroup
        property bool isSelected
        property color surfaceColor: "white"
        property color contentColor: "black"
        signal clicked()
        color: isSelected ? "lavender" : surfaceColor
    }
    component DTooltipHost: QtObject {
        property string text
        property var target
        property var hoverArea
    }
    component StyledText: Text { verticalAlignment: Text.AlignVCenter }
    component DFlickable: Flickable {}
    component DIcon: Item {
        property string name
        property int size
        property color color
    }
    component DBadge: Text { property color textColor }
    component DKeycap: Rectangle {
        property alias text: cap.text
        property bool tonal
        property color textColor
        implicitWidth: Math.max(28, cap.implicitWidth + 16)
        implicitHeight: 28
        color: "lavender"
        radius: 6
        Text { id: cap; anchors.centerIn: parent; font.pixelSize: 14; color: parent.textColor }
    }
    component DSearchField: TextInput {
        property int borderWidth
        property int focusedBorderWidth
        property color backgroundColor
        property string placeholderText
        property bool inputFocused: activeFocus
        property var keyForwardTargets
        Keys.forwardTo: keyForwardTargets
        signal focusStateChanged(bool hasFocus)
        onActiveFocusChanged: focusStateChanged(activeFocus)
    }
    component DActionButton: Item {
        property int buttonSize
        property string iconName
        property string tooltipText
        signal clicked()
    }
