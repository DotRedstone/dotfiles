"""使用 Qt 离屏加载 DMS 新旧插件入口。只在临时目录模拟 Quickshell 宿主。"""

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from PySide6.QtCore import QLibraryInfo, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem, QQuickWindow
from PySide6.QtTest import QTest


def write_module(root, module, stubs=None):
    directory = root / module.replace(".", "/")
    directory.mkdir(parents=True, exist_ok=True)
    for name, source in (stubs or {}).items():
        (directory / f"{name}.qml").write_text(source)
    entries = [f"module {module}"]
    for file in sorted(directory.glob("*.qml")):
        prefix = "singleton " if "pragma Singleton" in file.read_text() else ""
        entries.append(f"{prefix}{file.stem} 1.0 {file.name}")
    (directory / "qmldir").write_text("\n".join(entries) + "\n")


def prepare(source, root):
    # 不复制整套桌面。Qt 通过 qmldir 发现原本由 Quickshell 注册的类型。
    common = {"Style", "I18n", "Anims", "Appearance", "DAnim", "DColorAnim", "SpringMotion", "WardenStyle"}
    for folder in ("DCommon/Common", "DCommon/Widgets", "Widgets", "Modules/Plugins"):
        target = root / "qs" / folder
        target.mkdir(parents=True)
        for file in (source / folder).iterdir():
            if folder == "DCommon/Common" and file.suffix == ".qml" and file.stem not in common:
                continue
            if file.suffix in (".qml", ".js"):
                shutil.copyfile(file, target / file.name)
    # 离屏宿主不读取用户图标包，保留 WardenGlyphs 的真实未安装回退路径。
    write_module(root, "Quickshell", {
        "Singleton": "import QtQuick\nItem {}",
        "Quickshell": """pragma Singleton
import QtQuick
QtObject { function env(key) { return "" } }""",
    })
    write_module(root, "Quickshell.Io", {
        "FileView": """import QtQuick
QtObject {
    property string path
    property bool printErrors
    property bool watchChanges
    signal fileChanged()
    signal loadFailed(int error)
    signal loaded()
    function reload() { loadFailed(1) }
    function text() { return "" }
}""",
    })
    write_module(root, "Quickshell.Widgets", {
        "ClippingRectangle": "import QtQuick\nRectangle { clip: true }",
    })
    write_module(root, "qs.Modules.Plugins")
    write_module(root, "qs.Services", {"PopoutService": """pragma Singleton
import QtQuick
QtObject { property var colorPickerModal: null }"""})
    write_module(root, "qs.Common", {
        "I18n": "pragma Singleton\nimport QtQuick\nQtObject { function tr(term) { return term } }",
        "Theme": """pragma Singleton
import QtQuick
import qs.DCommon.Common as DC
QtObject {
    id: root
    readonly property var warden: DC.Style.warden
    readonly property real spacingXS: 4
    readonly property real spacingS: 8
    readonly property real spacingM: 12
    readonly property real fontSizeSmall: 12
    readonly property real fontSizeMedium: 14
    readonly property real fontSizeLarge: 16
    readonly property real cornerRadius: 16
    readonly property int fontWeightMedium: DC.Style.fontWeightMedium
    readonly property color primary: DC.Style.primary
    readonly property color surfaceText: DC.Style.surfaceText
    readonly property color surfaceVariantText: DC.Style.surfaceVariantText
    readonly property color outlineStrong: DC.Style.outlineStrong
    readonly property color chipSurface: DC.Style.chipSurface
    readonly property color error: DC.Style.error
    readonly property color errorHover: DC.Style.errorHover
    property color onError
    property Binding errorInk: Binding { target: root; property: "onError"; value: DC.Style.onErrorContainer }
}""",
        "Deprecation": "pragma Singleton\nimport QtQuick\nQtObject { function type() {} }",
    })
    shutil.copyfile(source / "Common/QmlUtils.js", root / "qs/Common/QmlUtils.js")
    write_module(root, "qs.DCommon.Common", {"Fonts": """pragma Singleton
import QtQuick
QtObject {
    readonly property string sans: "Sans"
    readonly property string icons: sans
    readonly property string mono: sans
    readonly property string display: sans
    function widestDigit() { return 8 }
    function textWidth() { return 8 }
}"""})
    write_module(root, "qs.Widgets")
    # 下拉浮窗需要 Wayland。此处仅验证 SelectionSetting 的映射和回写。
    write_module(root, "qs.DCommon.Widgets", {"DDropdown": """import QtQuick
Item {
    property bool showLabel: true
    property bool compactMode
    property bool downKeyOpens
    property string text
    property string description
    property string currentValue
    property var options
    signal valueChanged(string newValue)
}"""})


def compile_library(source, root):
    compiler = Path(QLibraryInfo.path(QLibraryInfo.LibraryExecutablesPath)) / "qmlcachegen"
    # Nix 的 qtbase 和 qtdeclarative 不共享 libexec 目录。
    if not compiler.is_file():
        compiler = shutil.which("qmlcachegen")
        if not compiler:
            raise SystemExit("请将对应 Qt 版本的 qtdeclarative/libexec 加入 PATH")
    files = [source / name for name in ("Common/Theme.qml", "Common/SettingsData.qml",
                                         "DCommon/Common/Style.qml", "DCommon/Common/WardenStyle.qml")]
    files.append(source / "Services/SettingsSearchService.qml")
    files.extend(source / "Modules/Settings" / name for name in ("ThemeSurfacesTab.qml", "WardenSettings.qml"))
    for folder in ("DCommon/Widgets", "Widgets", "Modules/Plugins"):
        files.extend((source / folder).glob("*.qml"))
    for file in files:
        subprocess.run([compiler, "--only-bytecode", "-o", root / "test.qmlc", file], check=True)
    print(f"Qt 已编译 {len(files)} 个 QML 文件")


def plugin_test(app, engine):
    fixture = Path(__file__).with_name("warden-plugin.qml")
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(fixture.resolve())))
    assert component.isReady(), component.errorString()
    window = QQuickWindow()
    item = component.create()
    assert item, component.errorString()
    item.setParentItem(window.contentItem())
    window.resize(600, 900)
    window.show()
    window.requestActivate()
    QTest.qWait(50)
    assert item.property("writes") == 0
    assert item.property("alerts") and item.property("volume") == 40
    item.reload()
    assert not item.property("alerts") and item.property("volume") == 75
    assert item.property("nameValue") == "Laptop"
    assert item.property("writes") == 0
    for width in (200, 288, 560):
        item.setWidth(width)
        QTest.qWait(25)
        assert item.property("titleFits") and item.property("labelsFit")
        assert item.property("stacked") == (width < 392)
        assert 0 < item.property("chipsWidth") <= width
        assert item.property("naturalWidth") > 288
    toggle, slider, field = item.childItems()[1:4]
    toggle.childItems()[-1].forceActiveFocus()
    QTest.keyClick(window, Qt.Key_Space)
    assert item.property("alerts") and item.property("writes") == 1
    slider.childItems()[-1].forceActiveFocus()
    QTest.keyClick(window, Qt.Key_Right)
    assert item.property("volume") == 76 and item.property("writes") == 2
    field.childItems()[-1].forceActiveFocus()
    QTest.keyClick(window, Qt.Key_End)
    QTest.keyClick(window, Qt.Key_X)
    QTest.keyClick(window, Qt.Key_Return)
    QTest.keyClick(window, Qt.Key_Tab)
    app.processEvents()
    assert item.property("nameValue") == "Laptopx" and item.property("writes") == 3
    item.selectEmpty()
    assert item.property("mode") == "" and item.property("writes") == 4
    assert item.focusRemove()
    QTest.keyClick(window, Qt.Key_Space)
    assert item.property("entryCount") == 0 and item.property("writes") == 5
    window.close()
    print("插件窄屏、重读、键盘操作与单次保存通过")


def smoke_test(app, root):
    engine = QQmlEngine()
    engine.addImportPath(str(root))
    warnings = []
    engine.warnings.connect(lambda messages: warnings.extend(m.toString() for m in messages))
    fixture = Path(__file__).with_name("warden-ui.qml")
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(fixture.resolve())))
    assert component.isReady(), component.errorString()
    item = component.create()
    assert isinstance(item, QQuickItem), component.errorString()
    for active in (True, False, True):
        item.setProperty("active", active)
        app.processEvents()
        assert item.property("field") == item.property("legacyField") == (16 if active else 4)
        assert item.property("weight") == item.property("legacyWeight") == (450 if active else 400)
        assert item.property("custom") == 7
        assert item.property("button") == item.property("legacyButton") == 20
        assert item.property("pressed") == item.property("legacyPressed") == (10 if active else 8)
        assert item.property("track") == item.property("legacyTrack")
    item.setProperty("primaryContainer", "red")
    assert item.property("track").red() == item.property("legacyTrack").red() == 255
    for role, background, ink in (("secondary", "#008000", "#ffffff"), ("tertiary", "#ffa500", "#000000"),
                                  ("unknown", "#ff0000", "#ffffff")):
        item.setProperty("selectionRole", role)
        assert item.property("track").name() == item.property("legacyTrack").name() == background
        assert item.property("selectedText").name() == ink
    item.setProperty("strongLabels", False)
    assert item.property("weight") == item.property("legacyWeight") == 400
    item.setProperty("fixedRadius", 3)
    assert item.property("field") == item.property("legacyField") == 3
    assert item.property("custom") == 7
    plugin_test(app, engine)
    assert not warnings, warnings
    print("新旧组件入口、动态取色、固定圆角、显式覆盖与回退通过")


if __name__ == "__main__":
    os.environ["QT_QPA_PLATFORM"] = "offscreen"
    os.environ["QT_QUICK_BACKEND"] = "software"
    application = QGuiApplication([])
    source = Path(sys.argv[1]).resolve() / "share/quickshell/dms"
    index = json.loads((source / "translations/settings_search_index.json").read_text())
    card, = (row for row in index if row["section"] == "wardenAppearance")
    assert card["page"] == "theme_surfaces" and "浮岛" in card["keywords"]
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        compile_library(source, root)
        prepare(source, root)
        smoke_test(application, root)
