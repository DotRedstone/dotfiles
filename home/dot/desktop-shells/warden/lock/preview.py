"""串行离屏测试。仅装入锁屏视觉组件、静态素材和合成数据。"""

import itertools
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parents[4] / "modules/system/desktop/warden-live/assets"
UI = (
    Path(sys.argv[1])
    if len(sys.argv) > 1
    else Path(shutil.which("dms")).resolve().parents[1] / "share/quickshell/dms"
).resolve()
OUT = HERE / "result-preview"
SCREENS = {"internal": (1755, 1097, 1.75), "external": (2560, 1440, 1)}
PALETTES = {
    "Dawn": ["#221915", "#f5eeec", "#4d3730", "#d4c6c1", "#f1bfaf", "#412319"],
    "Noon": ["#fafcfb", "#1e3831", "#d2e3de", "#46655d", "#357463", "#fdfefe"],
    "Sunset": ["#fcfbfa", "#38231e", "#e3d4d2", "#654b46", "#744035", "#fefdfd"],
    "Night": ["#151318", "#eae3ef", "#26232b", "#afa9b4", "#cec0ec", "#453a5f"],
}


def stage(tmp):
    patch = HERE / "lock.patch"
    files = re.findall(r"^\+\+\+ b/(.+)$", patch.read_text(), re.MULTILINE)
    helper = files.pop()
    assert helper == "Modules/Lock/LockTones.js"
    assert len(files) == 7
    cachegen = os.environ["QMLCACHEGEN"]
    for name in files:
        assert Path(name).stem in {
            "LockDateWidget",
            "LockNotificationsWidget",
            "LockStatusWidget",
            "LockStatusRow",
            "DesktopClockWidget",
            "DClockWidget",
            "DClockFace",
        }
        (tmp / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(UI / name, tmp / name)
    # 已安装的 UI 只在副本内反向试验，确认补丁完整后直接使用原始组件。
    if (UI / helper).is_file():
        shutil.copyfile(UI / helper, tmp / helper)
        mode = ["--reverse", "--dry-run", "--force"]
    else:
        mode = ["--forward"]
    subprocess.run(
        ["patch", "--batch", *mode, "--fuzz=0", "--no-backup-if-mismatch", "-p1", "-i", patch],
        cwd=tmp,
        check=True,
    )
    subprocess.run([cachegen, "-o", "check.jsc", helper], cwd=tmp, check=True)
    shutil.copyfile(tmp / "Modules/Lock/LockTones.js", tmp / "LockTones.js")
    for name in files:
        subprocess.run([cachegen, "-o", "check.qmlc", name], cwd=tmp, check=True)
        # 保留组件绑定，限定导入范围，不解析 qs 或 Quickshell 模块。
        source = re.sub(r"^import (qs\.|Quickshell).*?\n", "", (tmp / name).read_text(), flags=re.MULTILINE)
        source = re.sub(r'import ".*?/(\w+\.js)"', r'import "\1"', source)
        source = re.sub(
            r"\b(Style|Fonts|I18n|NotificationService|BatteryService|WeatherService|SessionService)\.",
            "Theme.",
            source,
        )
        source = (
            source.replace("LockPlacementService)", "Theme)")
            .replace("target: SessionService", "target: Theme")
            .replace("Notifications.NotificationCard", "NotificationCard")
        )
        (tmp / Path(name).name).write_text(source)
    for path in ("Common/WidgetPlacement.js", "DCommon/Common/Hct.js", "DCommon/Common/LayoutCodes.js"):
        shutil.copyfile(UI / path, tmp / Path(path).name)

    def function(path, name):
        return re.search(r"    function " + name + r"\(.*?\n    }", (UI / path).read_text(), re.DOTALL)[0]

    placement = "\n".join(
        function("Modules/Plugins/WidgetEditLayer.qml", n) for n in ("stockRect", "placeClocks")
    )
    (tmp / "Scene.qml").write_text((HERE / "Scene.qml").read_text().replace("// POSITION_FUNCTIONS", placement))
    (tmp / "Theme.qml").write_text(
        (HERE / "Theme.qml")
        .read_text()
        .replace("// FONT_FUNCTION", function("DCommon/Common/Fonts.qml", "widestDigit"))
    )
    (tmp / "qmldir").write_text("singleton Theme 1.0 Theme.qml\n")
    for name, body in STUBS.items():
        (tmp / f"{name}.qml").write_text("import QtQuick\n" + body)


STUBS = {
    "SystemClock": """QtObject {
        enum Precision { Minutes, Seconds }
        property int precision
        property bool enabled
        property date date: new Date(2026, 8, 30, sample.hour, 28)
    }""",
    "StyledText": """Text {
        property string resolvedFontFamily: Theme.defaultFontFamily
        font.family: resolvedFontFamily
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
        renderType: Text.NativeRendering
    }""",
    "DIcon": """Text {
        property string name
        property int size
        font.family: "Material Symbols Rounded"
        font.pixelSize: size
        text: name
        width: size; height: size
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }""",
    "AppIconRenderer": """Rectangle {
        property string iconValue; property real iconSize; property color iconColor
        property color colorOverride; property string fallbackText; property real fallbackRadius
        property color fallbackBackgroundColor; property color fallbackTextColor
        color: fallbackBackgroundColor; radius: fallbackRadius
        StyledText { anchors.centerIn: parent; text: parent.fallbackText; color: parent.fallbackTextColor; font.pixelSize: 11 }
    }""",
    "NotificationCard": """Rectangle {
        property var notificationData; property int groupCount; property bool interactive
        property bool headerOnly; property bool showActions; property bool showDismiss; property bool showClose
        property bool showTime; property bool animateHeight; property bool firstInGroup; property bool lastInGroup
        height: 70; color: Theme.hostSurface
        StyledText { x: 16; y: 12; text: parent.notificationData.summary; color: Theme.primary }
        StyledText { x: 16; y: 36; text: parent.notificationData.body; color: Theme.onSurface }
    }""",
    "ClippingRectangle": "Rectangle {clip: true}",
    "DFlickable": "Flickable {}",
    "Ref": "QtObject {property var service}",
    "DBlink": "QtObject {property var target; property bool running}",
    "DAnalogClock": """Item {property int hours; property int minutes; property int seconds
        property bool showSeconds; property bool showNumbers; property string dateText
        property color color; property color backgroundColor}""",
    "DOverlapClockFace": """Item {property string hours; property string minutes; property color color
        property color shadowColor; property string fontFamily; property int weight; property real renderScale}""",
}


def context(sample):
    return {
        "sample": sample,
        "SettingsData": {
            "lockDateFormat": "yyyy年M月d日 dddd"
            + (" '· September · Wednesday · September · Wednesday'" if sample["long"] else ""),
            "use24HourClock": True,
            "padHours12Hour": False,
            "showAmPm": False,
            "useFahrenheit": False,
            "lockScreenFontFamily": "",
            "clockDateFormat": "",
        },
        "LockMetrics": {
            "notificationCardWidth": 380,
            "notificationMaxHeight": 288,
            "notificationLimit": 5,
            "fieldWidth": 312,
            "effectsDuration": 0,
        },
        "KeyboardLayoutService": {
            "layoutCount": 2,
            "layoutKnown": True,
            "currentLayout": "English",
            "consumers": 0,
        },
        "MprisController": {
            "activePlayer": {
                "trackTitle": "Lake in September   " * 12,
                "trackArtist": "Studio",
                "playbackState": 0,
            }
        },
        "MprisPlaybackState": {"Playing": 1},
        "CavaService": {"cavaAvailable": False, "values": []},
        "NetworkService": {
            "networkAvailable": True,
            "networkStatus": "wifi",
            "wifiSignalIcon": "wifi",
            "vpnAvailable": True,
            "vpnConnected": True,
            "isWifiConnecting": False,
        },
        "NiriService": {"hasCasts": True, "hasActiveCast": True},
        "BluetoothService": {"available": True, "enabled": True, "connecting": False},
        "AudioService": {"sink": {"audio": True}, "sinkVolumeIconName": "volume_up", "sinkSilent": False},
    }


def cases():
    for phase, hour, mode in zip(PALETTES, [6, 12, 18, 22], [2, 1, 3, 2]):
        yield (
            phase,
            {
                "hour": hour,
                "mode": mode,
                "panel": phase != "Night",
                "long": phase == "Night",
                "fontScale": 1.35 if phase == "Night" else 1,
            },
        )
    yield "white", {"long": True, "fontScale": 1.5, "panel": False}
    yield "fallback", {"long": True, "fontScale": 1.5}
    yield "narrow", {"narrow": True, "long": True, "panel": False}
    yield "empty", {"groups": [], "date": False, "media": False, "power": False}
    yield (
        "custom",
        {"clock": {"style": "expressive", "colorMode": "custom", "customColor": "#ccffee", "twoTone": False}},
    )
    yield (
        "solid",
        {
            "clock": {"style": "expressive", "transparency": 1, "showDate": True, "showDigitalSeconds": True},
            "date": False,
        },
    )
    yield "desktop", {"desktop": True}
    yield "greeter", {"greeter": True}
    yield "disabled", {"disabled": True}


def walk(item):
    if item.isVisible():
        yield item
        for child in item.childItems():
            yield from walk(child)


def luminance(rgb):
    return sum(
        k * (v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
        for k, v in zip((0.2126, 0.7152, 0.0722), rgb)
    )


def contrast(c, bg):
    a, b = sorted((luminance(c.getRgbF()[:3]), luminance(bg.getRgbF()[:3])))
    return round((b + 0.05) / (a + 0.05), 2)


def render(tmp, screen, name, options):
    w, h, scale = SCREENS[screen]
    phase = name if name in PALETTES else "Noon"
    wall = "" if name == "white" else (ASSETS / (phase + ".svg")).as_uri()
    groups = [
        {
            "appName": app,
            "count": 999 if i == 0 else 2,
            "latestNotification": {"summary": "合成标题", "body": "合成正文", "time": i},
        }
        for i, app in enumerate(["山湖", "日历", "画册", "云朵", "画布", "画笔", "花园"])
    ]
    if options.get("long"):
        groups[0]["appName"] = "超长应用名称" * 16
    cols, rows = 128, round(128 * h / w)
    bg = QImage(ASSETS.as_posix() + "/" + phase + ".svg") if wall else QImage(cols, rows, QImage.Format_RGB32)
    if not wall:
        bg.fill(QColor("white"))
    assert not bg.isNull()
    bg = bg.scaled(cols, rows, Qt.KeepAspectRatioByExpanding, Qt.SmoothTransformation)
    rgb = [
        [0.6 * v / 255 for v in bg.pixelColor(x + (bg.width() - cols) // 2, y).getRgb()[:3]]
        for y in range(rows)
        for x in range(cols)
    ]
    levels = [round(luminance(color) * 255) for color in rgb] if name != "fallback" else []
    pixels = "".join(f"{v:02x}" for v in levels)
    sample = {
        "width": w,
        "height": h,
        "cols": cols,
        "rows": rows,
        "luma": [v / 255 for v in levels],
        "pixels": pixels,
        "wall": wall,
        "fox": (ASSETS / "fox.svg").as_uri(),
        "light": phase in ("Noon", "Sunset"),
        "palette": PALETTES[phase],
        "groups": groups,
        "mode": 2,
        "hour": 12,
        "long": False,
        "fontScale": 1,
        "panel": True,
        "media": True,
        "power": True,
        "narrow": False,
        "date": True,
        "greeter": False,
        "desktop": False,
        "disabled": False,
        "clock": {"style": "expressive"},
    }
    sample.update(options)
    view = QQuickView()
    for key, value in context(sample).items():
        view.rootContext().setContextProperty(key, value)
    view.setSource(QUrl.fromLocalFile(str(tmp / "Scene.qml")))
    root = view.rootObject()
    assert root and view.devicePixelRatio() == scale, view.errors()
    view.show()
    for _ in range(6):
        app.processEvents()
    root.place()
    for _ in range(6):
        app.processEvents()
    img = view.grabWindow()
    assert img.width() == round(w * scale) and img.height() == round(h * scale), img.size()
    items = {i.objectName(): i for i in walk(root) if i.objectName()}
    rects = {k: i.mapRectToItem(root, i.boundingRect()) for k, i in items.items()}
    rects["reserve"].setHeight(rects["reserve"].height() + items["reserve"].property("bottomOverflow"))
    for a, b in itertools.combinations(rects, 2):
        assert not rects[a].intersects(rects[b]), (name, a, b, rects)
    assert all(root.boundingRect().contains(r) for r in rects.values()), rects
    for region in ("status", "date"):
        if region not in items:
            continue
        group = items[region]
        bounds = group.boundingRect().adjusted(-1, -1, 1, 1)
        for part in walk(group):
            if part.property("text"):
                # 模拟的 DIcon 直接使用字体，按 DMS 的方形图标盒检查，排除字体行距。
                box = (
                    QRectF(0, 0, part.width(), part.height()) if part.property("name") else part.boundingRect()
                )
                rect = part.mapRectToItem(group, box)
                assert bounds.contains(rect), (name, region, part.property("text"), bounds, rect)
    notices = items["notices"]
    labels = [i.property("text") for i in walk(notices) if i.property("text")]
    assert ("合成正文" in labels) == (sample["mode"] == 3)
    assert ("合成标题" in labels) == (sample["mode"] == 3)
    if sample["mode"] == 1:
        assert not any(g["appName"] in labels for g in groups)
        assert any("1011" in t for t in labels), labels
    if sample["mode"] == 2 and sample["groups"]:
        assert groups[0]["appName"] in labels, labels
        for item in walk(notices):
            if item.property("text"):
                if item.property("text") == "999":
                    assert item.property("color") == QColor(sample["palette"][5])
                r = item.mapRectToItem(notices, item.boundingRect())
                assert notices.boundingRect().adjusted(-1, -1, 1, 1).contains(r), (r, labels)
    if not sample["groups"]:
        assert not labels
    clock = items["clock"]
    assert clock.property("wardenFace") == (name not in ("custom", "desktop", "disabled", "greeter"))
    if name == "custom":
        assert clock.property("minutesColor").name() == "#ccffee"
    assert clock.property("brightWall") == (name == "white")
    if name in ("white", "fallback"):
        assert rects["status"].left() - rects["clock"].right() >= 16
        assert rects["clock"].left() - rects["date"].right() >= 16
    panel, ink = map(QColor, sample["palette"][:2])
    ratios = {"panel": contrast(ink, panel)}
    assert ratios["panel"] >= 4.5
    if name in ("white", "solid"):
        back = img.pixelColor(0, 0) if name == "white" else panel
        for key in ("minutesColor", "accentColor"):
            ratios[key] = contrast(clock.property(key), back)
            assert ratios[key] >= 4.5, ratios
    if name == "fallback":
        assert rects["clock"].y() == 48 and rects["clock"].center().x() == w / 2
    if name in (*PALETTES, "white", "fallback", "narrow", "solid", "empty"):
        assert img.save(str(OUT / f"{screen}-{name}.png"))
    result = {
        "screen": screen,
        "case": name,
        "scale": scale,
        "pixels": [img.width(), img.height()],
        "boxes": {k: r.getRect() for k, r in rects.items()},
        "mode": sample["mode"],
        "minutes": clock.property("minutesColor").name(),
        "ratios": ratios,
        "labels": labels,
    }
    view.close()
    view.deleteLater()
    QCoreApplication.sendPostedEvents(None, QEvent.DeferredDelete)
    return result


if __name__ == "__main__":
    from PySide6.QtCore import QCoreApplication, QEvent, QRectF, Qt, QUrl, qVersion
    from PySide6.QtGui import QColor, QFontDatabase, QGuiApplication, QImage, QPainter
    from PySide6.QtQuick import QQuickView

    if os.environ.get("QT_QPA_PLATFORM") != "offscreen" or not __debug__:
        raise RuntimeError("请用 run.sh 启动离屏检查")
    app = QGuiApplication([])
    OUT.mkdir(exist_ok=True)
    screen = os.environ["SCREEN"]
    for font in (
        "google-sans-flex/GoogleSansFlex.ttf",
        "material-design-icons/variablefont/MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf",
    ):
        assert QFontDatabase.addApplicationFont(str(UI / "DCommon/assets/fonts" / font)) >= 0
    with tempfile.TemporaryDirectory(dir=OUT) as work:
        stage(Path(work))
        results = [render(Path(work), screen, n, opts) for n, opts in cases()]
    (OUT / f"{screen}.json").write_text(
        json.dumps({"qt": qVersion(), "cases": results}, ensure_ascii=False, indent=2)
    )
    print(screen, len(results), "PASS")
    if screen == "external":
        sheet = QImage(1440, 5 * 460, QImage.Format_RGB32)
        sheet.fill(QColor("#201e25"))
        with QPainter(sheet) as painter:
            painter.setRenderHint(QPainter.SmoothPixmapTransform)
            for x, display in enumerate(SCREENS):
                for y, phase in enumerate([*PALETTES, "white"]):
                    img = QImage(str(OUT / f"{display}-{phase}.png")).scaledToWidth(
                        704, Qt.SmoothTransformation
                    )
                    painter.drawImage(x * 720 + 8, y * 460 + (460 - img.height()) // 2, img)
        assert sheet.save(str(OUT / "screens.png"))
