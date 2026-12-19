"""使用 Qt 离屏加载 DMS 新旧插件入口。只在临时目录模拟 Quickshell 宿主。"""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from PySide6.QtCore import QLibraryInfo, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem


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
    for folder in ("DCommon/Common", "DCommon/Widgets", "Widgets"):
        target = root / "qs" / folder
        target.mkdir(parents=True)
        for file in (source / folder).iterdir():
            if folder == "DCommon/Common" and file.suffix == ".qml" and file.stem not in common:
                continue
            if file.suffix in (".qml", ".js"):
                shutil.copyfile(file, target / file.name)
    write_module(root, "Quickshell", {"Singleton": "import QtQuick\nQtObject {}"})
    write_module(root, "Quickshell.Widgets", {
        "ClippingRectangle": "import QtQuick\nRectangle { clip: true }",
    })
    write_module(root, "qs.Common", {
        "Deprecation": "pragma Singleton\nimport QtQuick\nQtObject { function type() {} }",
    })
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
    write_module(root, "qs.DCommon.Widgets")


def compile_library(source, root):
    compiler = Path(QLibraryInfo.path(QLibraryInfo.LibraryExecutablesPath)) / "qmlcachegen"
    files = [source / name for name in ("Common/Theme.qml", "Common/SettingsData.qml",
                                         "DCommon/Common/Style.qml", "DCommon/Common/WardenStyle.qml")]
    for folder in ("DCommon/Widgets", "Widgets", "Modules/Plugins"):
        files.extend((source / folder).glob("*.qml"))
    for file in files:
        subprocess.run([compiler, "--only-bytecode", "-o", root / "test.qmlc", file], check=True)
    print(f"Qt 已编译 {len(files)} 个 QML 文件")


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
    item.setProperty("fixedRadius", 3)
    assert item.property("field") == item.property("legacyField") == 3
    assert item.property("custom") == 7
    assert not warnings, warnings
    print("新旧组件入口、动态取色、固定圆角、显式覆盖与回退通过")


if __name__ == "__main__":
    os.environ["QT_QPA_PLATFORM"] = "offscreen"
    application = QGuiApplication([])
    source = Path(sys.argv[1]).resolve() / "share/quickshell/dms"
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        compile_library(source, root)
        prepare(source, root)
        smoke_test(application, root)
