"""离屏运行 Spotlight 的真实输入框、结果行和列表，替换数据源和所有执行入口。"""

import os
import re
import runpy
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PySide6.QtCore import QObject, QPoint, QPointF, Qt, QUrl
from PySide6.QtGui import QGuiApplication, QInputMethodEvent, QWheelEvent
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

here = Path(__file__).resolve().parent
if os.environ.get("QT_QPA_PLATFORM", "").split(":")[0] != "offscreen" or Path.home() != Path.cwd():
    raise SystemExit("请通过 check.sh 在临时 HOME 和离屏 Qt 中运行")
source = Path(sys.argv[1])
output = Path(sys.argv[2])
stage = sys.argv[3]
host = runpy.run_path(str(here.parents[4] / "scripts/test-warden-ui.py"))
module = host["write_module"]
app = QGuiApplication([])
tmp = tempfile.TemporaryDirectory()
root = Path(tmp.name)
host["prepare"](source, root)
module(
    root,
    "Quickshell.Widgets",
    {
        "IconImage": "import QtQuick\nImage { id: mock; property real implicitSize; property alias backer: mock }"
    },
)
common = root / "qs/Common"
for file in ["LauncherKeybinds.js", "KeyUtils.js", "htmlElide.js"]:
    shutil.copyfile(source / "Common" / file, common / file)
fonts = root / "qs/DCommon/Common/Fonts.qml"
fonts.write_text(
    fonts.read_text()
    .replace("icons: sans", 'icons: "Material Symbols Rounded"')
    .replace('"Sans"', '"Maple Mono NF"')
)
folder = Path("Modals/DLauncherV2")
src = source / folder
target = root / "qs" / folder
(target / "Components").mkdir(parents=True)
for name in [
    "ResultsList",
    "SpotlightLauncherContent",
    "Components/LauncherSearchField",
    "Components/LauncherMetrics",
    "Components/LauncherRow",
    "Components/LauncherHighlight",
]:
    file = name + ".qml"
    shutil.copyfile(src / file, target / file)
shutil.copyfile(src / "NavigationHelpers.js", target / "NavigationHelpers.js")
if stage != "before":
    subprocess.run(
        [
            "patch",
            "--batch",
            "--forward",
            "--fuzz=0",
            "-p1",
            "-d",
            root / "qs",
            "-i",
            here / "app-results.patch",
        ],
        check=True,
    )
results = target / "ResultsList.qml"
# 用普通数组替代 Quickshell 的 ScriptModel，保留原始映射和视图。
results.write_text(re.sub(r"model: ScriptModel \{[^}]+\}", "model: root._visualRows", results.read_text()))
props = set(re.findall(r"Theme\.(\w+)", "\n".join(f.read_text() for f in target.rglob("*.qml"))))
theme = """pragma Singleton
import QtQuick
import qs.DCommon.Common
QtObject {
    id: root
    function fullRadius(w, h) { return Style.fullRadius(w, h) }
    function withAlpha(c, a) { return Style.withAlpha(c, a) }
    readonly property real densityStepS: densityLevel * spacingXS
    readonly property real densityStepM: densityLevel * spacingS
    readonly property real densityStepXS: densityLevel * spacingXXS
"""
for p in sorted(
    props
    - {
        "fullRadius",
        "withAlpha",
        "foregroundColor",
        "isFloatingWindow",
        "densityStepS",
        "densityStepM",
        "densityStepXS",
    }
):
    if p.startswith("on"):
        theme += f"""    property color {p}
    property Binding bind_{p}: Binding {{ target: root; property: "{p}"; value: Style.{p} }}
"""
    else:
        theme += f"    readonly property var {p}: Style.{p}\n"
module(
    root,
    "qs.Common",
    {
        "Theme": theme + "}",
        "SettingsData": "pragma Singleton\nimport QtQuick\nQtObject { property var launcherKeybinds: ({}); property bool spotlightBarShowModeChips: false }",
        "I18n": """pragma Singleton
import QtQuick
QtObject { property bool isRtl: false; function tr(t) { return ({"Spotlight Search":"搜索应用","No apps found":"未找到应用","Apps":"应用","Plugins":"插件","All":"全部","Files":"文件"})[t] || t } }""",
    },
)
# 只复用纯导航和文本高亮，禁止实例化真实服务。
controller = (here / "Controller.qml").read_text().rstrip()[:-1]
upstream = (src / "Controller.qml").read_text()
for fn in [
    "updateSelectedItem",
    "_applyHighlights",
    "_highlightField",
    "_escapeRichText",
    "selectNext",
    "selectPrevious",
    "selectPageDown",
    "selectPageUp",
]:
    controller += re.search(rf"^    function {fn}\(.*?^    }}", upstream, re.MULTILINE | re.DOTALL)[0] + "\n"
stub = "import QtQuick\nItem { property var item; property var controller; property bool externalHighlight; property bool isSelected; property int flatIndex; signal clicked(); signal rightClicked(real mouseX, real mouseY) }"
module(root, "qs.Modals.DLauncherV2.Components", {"LauncherTile": stub})
module(
    root,
    "qs.Modals.DLauncherV2",
    {
        "Controller": controller + "}",
        "TileItem": stub,
        "LauncherContextMenu": "import QtQuick\nItem { property var controller; property var searchField; property var parentHandler; property var transientSurfaceTracker; signal editAppRequested(var app) }",
        "AppEditView": "import QtQuick\nItem { property var editingApp; property string editAppId; signal closeRequested() }",
        "ActionPanel": "import QtQuick\nItem { property var controller; property var selectedItem; property bool expanded; property bool animating; function hide() {} }",
        "ClipboardLauncherPreview": "import QtQuick\nItem { property var entry }",
        "SourceBadge": "import QtQuick\nItem { property string source; property real glyphSize }",
        "SectionHeader": """import QtQuick
import qs.DCommon.Common
Item {
    property var controller; property var section; property var transientSurfaceTracker; property var focusReturnTarget
    property bool popupAbove; property string viewMode; property bool canCollapse; property bool canChangeViewMode
    height: Style.buttonHeightXS
    Text { x: Style.spacingL; anchors.verticalCenter: parent.verticalCenter; text: parent.section?.title ?? ""; color: Style.primary; font.pixelSize: Style.fontSizeSmall }
}""",
    },
)
engine = QQmlEngine()
engine.addImportPath(str(root))
warnings = []
engine.warnings.connect(lambda messages: warnings.extend(x.toString() for x in messages))
component = QQmlComponent(engine, QUrl.fromLocalFile(str(here / "Preview.qml")))
assert component.isReady(), component.errorString()
window = QQuickWindow()
scale = window.devicePixelRatio()
assert scale in (1, 1.75)
width, height = (1755, 1097) if scale > 1 else (2560, 1440)
assert app.primaryScreen().size().toTuple() == (width, height), app.primaryScreen().size()
item = component.createWithInitialProperties({"screenHeight": height, "warden": stage != "default"})
assert item, component.errorString()
item.setParentItem(window.contentItem())
window.resize(int(item.width()), 640)
window.show()
window.requestActivate()
QTest.qWait(90)


def by_id(name):
    for obj in item.findChildren(QObject):
        context = engine.contextForObject(obj)
        if context and context.nameForObject(obj) == name:
            return obj
    raise AssertionError(name)


def children(parent):
    for child in parent.childItems():
        yield child
        yield from children(child)


def save(name):
    QTest.qWait(140)
    window.resize(int(item.width()), int(item.height()))
    QTest.qWait(50)
    assert window.width() <= width and window.height() <= height - item.property("modalY")
    if stage != "default":
        assert window.grabWindow().save(str(output / f"{stage}-{scale:g}-{name}.png"))


def key(code, modifiers=Qt.NoModifier):
    QTest.keyClick(window, code, modifiers)
    QTest.qWait(55)
    assert window.activeFocusItem() == editor


def selected(index):
    assert ctrl.property("selectedFlatIndex") == view.property("currentIndex") == index
    rows = [r for r in children(view) if r.property("isSelected") and r.property("flatIndex") is not None]
    assert len(rows) == 1 and rows[0].property("flatIndex") == index
    row = rows[0]
    y = row.mapToItem(view, QPointF()).y()
    return y >= view.property("fadeTopInset") - 1 and y + row.height() <= view.height() + 1


def wheel(delta):
    pos = QPointF(150, 210)
    app.sendEvent(
        window,
        QWheelEvent(
            pos, pos, QPoint(), QPoint(0, delta * 120), Qt.NoButton, Qt.NoModifier, Qt.NoScrollPhase, False
        ),
    )
    QTest.qWait(100)


field = by_id("searchInput")
view = by_id("mainListView")
ctrl = by_id("searchController")
editor = window.activeFocusItem()
assert editor == by_id("textInput")
app.sendEvent(editor, QInputMethodEvent("zhong", []))
save("ime")
assert field.property("composing") and not field.property("placeholderVisible")
assert not field.property("text") and not ctrl.property("searchQuery")
app.sendEvent(editor, QInputMethodEvent("", []))
assert not field.property("composing") and field.property("placeholderVisible")
app.sendEvent(editor, QInputMethodEvent("zhong", []))
event = QInputMethodEvent()
event.setCommitString("中")
app.sendEvent(editor, event)
save("rows")
assert not field.property("composing") and ctrl.property("searchQuery") == "中"
assert view.property("count") == 37 and selected(1)
texts = [obj for obj in children(view) if obj.isVisible() and obj.property("text")]
title = next(t for t in texts if "Atlas" in t.property("text"))
subtitle = next(t for t in texts if "offline synthetic" in t.property("text"))
assert any(t.property("text") == "中" for t in texts)
assert any("Lab &amp; Tools &lt;Demo&gt;" in t.property("text") for t in texts)
fixed = stage == "after"
assert (title.parentItem().height() <= title.parentItem().parentItem().height()) == fixed
if fixed:
    assert title.property("truncated") and subtitle.property("truncated")
    assert subtitle.height() < title.height()
title_height = title.height()

key(Qt.Key_Down)
assert selected(2)
key(Qt.Key_Up)
assert selected(1)
key(Qt.Key_J, Qt.ControlModifier)
assert selected(2)
key(Qt.Key_K, Qt.ControlModifier)
assert selected(1)
key(Qt.Key_PageDown)
QTest.mouseMove(window, QPoint(180, 175))
save("hover")
assert selected(9)
assert any(r.property("hovered") and r.property("flatIndex") not in (None, 9) for r in children(view))
key(Qt.Key_Return)
assert ctrl.property("executions") == 1 and ctrl.property("acceptedIndex") == 9
for index in (17, 25, 33, 36):
    key(Qt.Key_PageDown)
    assert selected(index)
wheel(30)
assert not selected(36)
key(Qt.Key_Down)
save("last")
last = selected(36)
assert last == fixed
for index in (28, 20, 12, 4, 1):
    key(Qt.Key_PageUp)
    assert selected(index)
wheel(-30)
assert not selected(1)
key(Qt.Key_Up)
save("first")
first = selected(1)
assert first == fixed
key(Qt.Key_X)
save("empty")
assert view.property("count") == 0
assert any(t.isVisible() and t.property("text") == "未找到应用" for t in children(item))
key(Qt.Key_Escape)
assert item.property("closed") == 1 and ctrl.property("executions") == 1
assert not warnings, sorted(set(warnings))
print(
    f"{stage} {width}x{height} @{scale:g}: title={title_height:g}, first={first}, last={last}, IME/hover/keys/empty OK"
)
window.close()
