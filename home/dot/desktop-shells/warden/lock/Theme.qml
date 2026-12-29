pragma Singleton
import QtQuick

QtObject {
    id: root
    property bool warden: !sample.disabled
    property bool isLightMode: sample.light
    property color hostSurface: sample.palette[0]
    property color onSurface: sample.palette[1]
    property color secondaryContainer: sample.palette[2]
    property alias onSecondaryContainer: root.onSurface
    property color onSurfaceVariant: sample.palette[3]
    property color primary: sample.palette[4]
    property color accentInk: sample.palette[5]
    property alias onPrimary: root.accentInk
    property color screenOffColor: "black"
    property color lockScreenContentColor: "white"
    property color notificationFloatingSurface: hostSurface
    property color readableSurface: hostSurface
    property color outlineMedium: withAlpha(onSurface, 0.12)
    property color outlineVariant: outlineMedium
    property color onSurface_38: withAlpha(onSurface, 0.38)
    property real stateLayerPressed: 0.1
    property real pendingOpacity: 0.6
    property int spacingXXS: 2
    property int spacingXS: 4
    property int spacingS: 8
    property int spacingM: 12
    property int spacingL: 16
    property int spacingXL: 24
    property int buttonHeightXS: 32
    property int buttonHeightS: 40
    property int buttonHeightM: 56
    property int listItemTwoLineHeight: 72
    property int iconSizeSmall: 16
    property int iconSize: 24
    property int groupedListOuterRadius: 22
    property int groupedListGap: 2
    property int layerOutlineWidth: 1
    property int outlineWidthFocused: 2
    property int dividerWidth: 1
    property int cornerRadiusXS: 4
    property int cornerRadiusM: 12
    property int cornerRadius: 16
    property int fontWeight: 450
    property int fontWeightMedium: 550
    property int fontSizeSmall: Math.round(12 * sample.fontScale)
    property int fontSizeMedium: Math.round(14 * sample.fontScale)
    property int fontSizeLarge: Math.round(16 * sample.fontScale)
    property int fontSizeXLarge: Math.round(20 * sample.fontScale)
    property int fontSizeDisplay: 48
    property string defaultFontFamily: "Google Sans Flex"
    property var expressiveCurves: ({expressiveEffects:[0.2,0,0,1,1,1]})
    function fontFor(token) { return defaultFontFamily }
    function withAlpha(c, a) { return Qt.rgba(c.r,c.g,c.b,a) }
    function fullRadius(w, h) { return Math.min(w, h) / 2 }
    function locale() { return Qt.locale("zh_CN") }
    function tr(key) { return key }
    property FontMetrics metrics: FontMetrics {}
    // FONT_FUNCTION
    property var groupedNotifications: sample.groups
    function notificationAppIcon() { return "" }
    function notificationImageSource() { return "" }
    function notificationFallbackIcon() { return "" }
    property var weather: ({available:true, temp:-12, wCode:0})
    function getWeatherIcon() { return "cloud" }
    property bool batteryAvailable: true
    property string displayBatteryLevelText: "100"
    property bool isLowBattery: false
    property bool isCharging: false
    property bool isPluggedIn: false
    function getBatteryIcon() { return "battery_full" }
    function sampleFor(screen, key) {
        return sample.pixels ? {pixels: sample.pixels} : null
    }
    signal sessionResumed()
}
