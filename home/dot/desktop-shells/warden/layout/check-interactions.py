"""用 Qt 离屏宿主验证控制中心按键冒泡与曲名可见性。"""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
MEDIA = "Modules/DBar/Widgets/Media.qml"
PANEL = "Modules/ControlCenter/ControlCenterContent.qml"

parser = argparse.ArgumentParser()
parser.add_argument("ui", type=Path)
parser.add_argument("--integrated", action="store_true", help="输入已包含两份补丁")
args = parser.parse_args()
if not __debug__:
    parser.error("不可禁用断言")

sandbox = tempfile.TemporaryDirectory()
base = Path(sandbox.name)
for key in list(os.environ):
    if key not in ("PATH", "QT_PLUGIN_PATH", "QML_IMPORT_PATH", "QT_SCALE_FACTOR", "LD_LIBRARY_PATH"):
        del os.environ[key]
os.environ.update(HOME=str(base), XDG_RUNTIME_DIR=str(base), XDG_CONFIG_HOME=str(base),
                  XDG_CACHE_HOME=str(base), TMPDIR=str(base), QT_QPA_PLATFORM="offscreen",
                  QT_QUICK_BACKEND="software", QML_DISABLE_DISK_CACHE="1", LANG="C.UTF-8")

from PySide6.QtCore import Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest

app = QGuiApplication([])
for file in (MEDIA, PANEL):
    (base/file).parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(args.ui/file, base/file)

# 保留实际滚动实现，以宿主替代装饰和 Quickshell 单例。
for file in ("Widgets/ScrollConstants.js", "Widgets/Reveal.js", "Common/WheelInput.js"):
    shutil.copyfile(args.ui/"DCommon"/file, base/Path(file).name)
flick = (args.ui/"DCommon/Widgets/DFlickable.qml").read_text()
(base/"DFlickable.qml").write_text(re.sub(r"^import qs\..*\n", "", flick, flags=re.M)
                                  .replace("../Common/WheelInput.js", "WheelInput.js")
                                  .replace("Style.spacingXL", "24"))
for name in ("DScrollbar", "DHorizontalScrollbar"):
    (base/f"{name}.qml").write_text("""import QtQuick
import QtQuick.Controls
ScrollBar {
    property var targetFlickable
    property bool allowed
    property bool _scrollBarActive
    property Timer hideTimer: Timer {}
}""")
(base/"DEdgeFade.qml").write_text("import QtQuick\nItem { property var target; property int length }")
(base/"qmldir").write_text("singleton Theme 1.0 Theme.qml\n")
(base/"Theme.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject { property var warden: ({}) }")

HOST = """import QtQuick
Item {
    property int passed: 0
    Keys.onPressed: event => { passed++; event.accepted = true }
    FocusScope {
        id: root
        focus: true
        property var host: root
        property bool editMode: false
        property bool anyModalOpen: false
        property bool contentOverflows: contentFlickable.contentHeight > contentFlickable.height
        property alias offset: contentFlickable.contentY
        property alias extent: contentFlickable.contentHeight
        property bool lyricActive: false
        property alias shown: mediaText.visible
        property alias budget: contentRoot.measuredTextWidth
        property alias natural: contentRoot.naturalTextWidth
        property alias consume: child.consume
        property alias childKeys: child.count
        function enableWarden(on) { Theme.warden = on ? ({}) : null }
        function focusChild() { child.forceActiveFocus() }
        DFlickable {
            id: contentFlickable
            width: 456; height: 1031; contentHeight: 1206; fadeEdges: false
        }
        Item {
            id: child
            property bool consume: false
            property int count: 0
            Keys.onPressed: event => { count++; event.accepted = consume }
        }
        Item {
            id: contentRoot
            property real measuredTextWidth: 2
            property real naturalTextWidth: 72
            Text {
                id: mediaText
                font.pixelSize: 12
                visible: VISIBILITY
            }
        }
        HANDLER
    }
}"""


def verify(patched):
    media = (base/MEDIA).read_text()
    visibility = media.split("id: mediaText", 1)[1].split("visible:", 1)[1].splitlines()[0]
    assert "visible: root.lyricActive" in media.split("MediaLyricLine {", 1)[1]
    panel = (base/PANEL).read_text()
    handler = panel.split("    Keys.onEscapePressed:", 1)[0].split("    function handleEscape()", 1)[1]
    handler = handler.split("\n    }", 1)[1]
    file = base/f"Test{int(patched)}.qml"
    file.write_text(HOST.replace("VISIBILITY", visibility).replace("HANDLER", handler))
    view = QQuickView()
    view.setSource(QUrl.fromLocalFile(str(file)))
    view.show()
    view.requestActivate()
    QTest.qWait(50)
    parent = view.rootObject()
    assert parent and view.isActive(), view.errors()
    root = parent.childItems()[0]
    root.forceActiveFocus()

    def press(key, offset, passed, modifier=Qt.NoModifier):
        before = parent.property("passed")
        QTest.keyClick(view, key, modifier)
        assert root.property("offset") == offset
        assert parent.property("passed") - before == passed

    up, down = Qt.Key_PageUp, Qt.Key_PageDown
    for enabled in (False, True):
        root.enableWarden(enabled)
        for lyric in (False, True):
            root.setProperty("lyricActive", lyric)
            for width in (2, 7, 12, 96):
                root.setProperty("budget", width)
                assert root.property("shown") == (not lyric and (not patched or not enabled or width >= 12))
        root.setProperty("lyricActive", False)
        root.setProperty("natural", 6)
        root.setProperty("budget", 6)
        assert root.property("shown")
        root.setProperty("natural", 72)
        paging = patched and enabled
        press(up, 0, 1)
        press(down, 175 if paging else 0, int(not paging))
        press(down, 175 if paging else 0, 1)
        press(up, 0, int(not paging))
    for flag in ("editMode", "anyModalOpen"):
        root.setProperty(flag, True)
        press(down, 0, 1)
        root.setProperty(flag, False)
    root.setProperty("extent", 800)
    press(down, 0, 1)
    root.setProperty("extent", 1206)
    press(down, 0, 2, Qt.ControlModifier)
    root.focusChild()
    assert root.hasActiveFocus() and view.activeFocusItem() != root
    for consume in (False, True):
        root.setProperty("consume", consume)
        press(down, 0, int(not consume))
        press(up, 0, int(not consume))
    assert root.property("childKeys") == 4
    view.close()
    print("候选通过" if patched else "基线已复现")


if not args.integrated:
    verify(False)
    for patch in ("media.patch", "page.patch"):
        subprocess.run(["patch", "--batch", "--forward", "--fuzz=0", "-p1", "-i", HERE/patch],
                       cwd=base, check=True)
verify(True)
