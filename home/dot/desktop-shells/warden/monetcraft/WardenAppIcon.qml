import QtQuick
import Quickshell.Widgets
import qs.DCommon.Common

Item {
    id: root

    property string appId: ""
    property string source: ""
    property color iconColor: Style.surfaceText
    property alias asynchronous: original.asynchronous
    property alias mipmap: original.mipmap
    readonly property string glyph: WardenGlyphs.app(appId) || WardenGlyphs.app(source)
    readonly property int status: glyph ? Image.Ready : original.status

    IconImage {
        id: original
        anchors.fill: parent
        source: root.glyph ? "" : root.source
        smooth: root.smooth
        visible: !root.glyph
    }

    Text {
        anchors.fill: parent
        text: root.glyph
        visible: !!text
        font.family: WardenGlyphs.family
        font.pixelSize: Math.max(1, Math.round(Math.min(width, height)))
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: root.iconColor
    }
}
