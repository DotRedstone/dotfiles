"""用合成屏幕、内存会话和包内几何组件验证可选桌面布局。"""
import math
import json
import os
from pathlib import Path
import sys
import tempfile

from petal import INSTANCE, change, plan

if not __debug__:
    raise RuntimeError("不要禁用断言")
tmp = tempfile.TemporaryDirectory()
base = Path(tmp.name)
for key in list(os.environ):
    if key not in ("PATH", "QML_IMPORT_PATH", "QT_PLUGIN_PATH", "LD_LIBRARY_PATH"):
        del os.environ[key]
os.environ.update(HOME=tmp.name, XDG_CONFIG_HOME=tmp.name, XDG_CACHE_HOME=tmp.name,
                  XDG_RUNTIME_DIR=tmp.name, QML_DISABLE_DISK_CACHE="1")
from PySide6.QtCore import QCoreApplication, QUrl
from PySide6.QtQml import QQmlComponent, QQmlEngine

ui = Path(sys.argv[1])
app = QCoreApplication([])
engine = QQmlEngine()
# 只替代全局状态，直接加载包内锚点、限位和逐屏坐标实现。
geometry = (ui/"Modules/Plugins/DesktopWidgetGeometry.qml").read_text()
(base/"Geometry.qml").write_text(geometry.replace("import qs.Common", ""))
(base/"qmldir").write_text("singleton SessionData 1.0 SessionData.qml\nsingleton SettingsData 1.0 SettingsData.qml\n")
(base/"SettingsData.qml").write_text("""pragma Singleton
import QtQuick
QtObject { function getScreenDisplayName(screen) { return screen?.name ?? "" } }""")
(base/"SessionData.qml").write_text("""pragma Singleton
import QtQuick
QtObject {
    property var desktopWidgetInstancePositions: ({})
    property var desktopWidgetGridSettings: ({})
    property var lockScreenWidgetGridSettings: ({})
    function getWidgetGridSetting(lock, key, name, fallback) { return fallback }
}""")
registry = (ui/"Services/DesktopWidgetRegistry.qml").read_text()
show = registry[registry.index("    function showsOnScreen("):registry.index("    function getDefaultSize(")]
(base/"Test.qml").write_text("""import QtQuick
Geometry {
    function seed(data) { SessionData.desktopWidgetInstancePositions = JSON.parse(data) }
    function configure(data) { instanceData = JSON.parse(data) }
    function shown() { return showsOnScreen(instanceData.config.displayPreferences,screen) }
""" + show + "}")
component = QQmlComponent(engine, QUrl.fromLocalFile(str(base/"Test.qml")))
obj = component.create()
assert obj, component.errors()
inner = ("A", 1755, 1097, 1.75)
outer = ("B", 2560, 1440, 1)
small = ("C", 800, 600, 1.25)
tiny = ("D", 720, 400, 1.5)
plugin = "demoPetal"
empty = plan(None, [])
assert empty["settings"]["desktopWidgetInstances"] == []
assert not empty["session"]["desktopWidgetInstancePositions"]
assert not plan(plugin, [tiny])["settings"]["desktopWidgetInstances"]
for invalid in ([inner, inner], [("all", 800, 600, 1)], [("X", 800, 600, 0)]):
    try:
        plan(plugin, invalid)
    except ValueError:
        continue
    raise AssertionError(invalid)


def overlap(a, b):
    x, y, w, h = a
    u, v, p, q = b
    return max(0, min(x+w, u+p)-max(x, u))*max(0, min(y+h, v+q)-max(y, v))


def physical(rect, scale):
    x, y, w, h = rect
    left, top = math.floor(x*scale), math.floor(y*scale)
    return left, top, math.ceil((x+w)*scale)-left, math.ceil((y+h)*scale)-top


for wide in (False, True):
    data = plan(plugin, [inner, outer, small, tiny], wide)
    assert data["skipped"] == ["D"]
    old = {"other": {"A": {"x": 5}}}
    instances, positions = change([], old, data)
    instance, = instances
    later = {"id": "added_later"}
    assert change(instances+[later], positions, data, undo=True) == ([later], old)
    assert change(instances, positions, data, undo=True) == ([], old)
    for args in [([later], old, False), ([], positions, False), (instances, old, True),
                 ([dict(instance, enabled=False)], positions, True)]:
        try:
            change(args[0], args[1], data, undo=args[2])
        except ValueError:
            continue
        raise AssertionError(args)
    obj.setProperty("instanceId", INSTANCE)
    obj.configure(json.dumps(instance))
    obj.seed(json.dumps(data["session"]["desktopWidgetInstancePositions"]))
    # 同一份会话中切换输出，模拟拔屏、仅剩一屏、未知屏和重新接入。
    for key, w, h, scale in (inner, outer, inner, tiny, small, outer):
        obj.setProperty("screen", dict(name=key, width=w, height=h))
        assert obj.shown() == (key != "D")
        if not obj.shown():
            continue
        actual = tuple(obj.property("widget"+k) for k in ("X", "Y", "Width", "Height"))
        assert actual[:2] == ((64, 112) if key == "B" else (40, 80))
        assert actual[2:] == ((400, 190) if wide and key != "C" else (200, 200))
        assert all((v*scale).is_integer() for v in map(float, actual[:2]))
        if wide and key == "A":
            assert physical(actual, scale)[3] == 333
        barriers = [(0, 0, w, 51), (w-464, 58, 456, h-66), (0, h-120, w, 120)]
        assert all(not overlap(actual, b) for b in barriers)
        assert all(not overlap(physical(actual,scale), physical(b,scale)) for b in barriers)
        assert overlap((w-240, 80, 200, 200), barriers[1]) == 40000
        print(key, scale, actual)
    for screen in (inner, outer):
        single = plan(plugin, [screen], wide)
        assert single["settings"]["desktopWidgetInstances"][0]["config"]["displayPreferences"] == [screen[0]]
obj.seed("{}")
assert not obj.property("hasSavedPosition")
print("零实例、两种尺寸、拔插筛选、小屏降级、右侧负对照和清空位置通过")
