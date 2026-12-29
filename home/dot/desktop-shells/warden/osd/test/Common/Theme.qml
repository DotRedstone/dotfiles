pragma Singleton
import QtQuick
QtObject {
    property bool isLightMode: false
    property bool enabled: true
    property var warden: enabled ? ({
        fieldRadius: 14, iconWeight: 450, filledIconWeight: 500,
        selectedContainer: isLightMode ? "#e3dff7" : "#4c4664",
        selectedText: onSurface, buttonRadius: () => 14
    }) : null
    property int fontSizeSmall: 18
    property int fontWeightMedium: 600
    property int spacingS: 8
    property int spacingM: 12
    property int buttonHeightS: 40
    property int osdHeight: 60
    property int iconSize: 24
    property color primary: isLightMode?"#645090":"#d0bcff"
    property color onPrimary
    property Binding primaryBinding: Binding {
        target: Theme
        property: "onPrimary"
        value: Theme.isLightMode ? "white" : "#381e72"
    }
    property color onSurface: isLightMode?"#1d1b20":"#e6e0e9"
    property color secondaryContainer: primary
    property color onSecondaryContainer: onPrimary
    function fullRadius(w,h) { return Math.min(w,h)/2 }
}
