"""在临时 QtTest 宿主中验证 Warden 控制中心，不启动 Quickshell。"""

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
CC = "Modules/ControlCenter"


def module(root, name, types):
    path = root / name.replace(".", "/")
    path.mkdir(parents=True, exist_ok=True)
    for key, body in types.items():
        (path / f"{key}.qml").write_text(body + "\n")
    lines = [f"module {name}"]
    for file in sorted(path.glob("*.qml")):
        prefix = "singleton " if "pragma Singleton" in file.read_text() else ""
        lines.append(f"{prefix}{file.stem} 1.0 {file.name}")
    (path / "qmldir").write_text("\n".join(lines) + "\n")


def singleton(body):
    return f"pragma Singleton\nimport QtQuick\nQtObject {{ {body} }}"


def prepare(src, root, output):
    files = {
        "Common": "GridLayout.js QmlUtils.js",
        "DCommon/Common": "Style.qml WardenStyle.qml DAnim.qml Shape.js Surface.js Contrast.js Accents.js Hct.js",
        "DCommon/Widgets": "FocusRing.qml StateLayer.qml DBlink.qml DRipple.qml",
        "Widgets": "FocusRing.qml StateLayer.qml DEditableGrid.qml DEditableGridSlot.qml",
        CC: "CcMetrics.qml",
        f"{CC}/Widgets": "CcTile.qml BluetoothTile.qml DndTile.qml NightModeTile.qml AudioDeviceTile.qml",
        f"{CC}/Components": "QuickTilesGroup.qml CcTileLoader.qml CcTileGrid.qml CcTileSlot.qml",
        f"{CC}/utils": "widgets.js sections.js",
    }
    for folder, names in files.items():
        target = root / "qs" / folder
        target.mkdir(parents=True, exist_ok=True)
        for name in names.split():
            shutil.copyfile(src / folder / name, target / name)

    test = (HERE / "tst_controls.qml").read_text()
    (root / "tst_controls.qml").write_text(test.replace("OUTPUT_PATH", json.dumps(str(output))))
    (root / "qs/Common/settings").mkdir()
    (root / "qs/Common/settings/SettingsSpec.js").write_text("var SPEC = {};\n")
    module(root, "Quickshell", {"Singleton": "import QtQuick\nItem {}"})
    module(root, "Quickshell.Bluetooth", {"BluetoothDeviceState": singleton("enum State { Connecting }")})
    module(root, "qs.DCommon.Common", {"Fonts": singleton(
        'property string sans: "Sans"; property string mono: "Monospace"; property string display: sans')})
    module(root, "qs.Widgets", {})
    module(root, "qs.Modules.ControlCenter", {})
    module(root, "qs.DCommon.Widgets", {
        "StyledText": "import QtQuick\nText {}",
        "DIcon": """import QtQuick
Text {
    property string name
    property real size
    property bool filled
    text: name.slice(0, 1).toUpperCase()
    font.pixelSize: size * 0.7
}""",
        "DTooltipHost": """import QtQuick
Item {
    property string text; property bool multiline; property Item target; property string side
    property bool shown; property bool presenting
    function present() {}
    function dismiss() {}
}""",
        "DSlider": """import QtQuick
Item {
    property int minimum; property int maximum; property int step; property string unit
    property int value; signal sliderValueChanged(int newValue)
}""",
        "DRingGauge": "import QtQuick\nItem { property real value; property color ringColor }",
    })
    module(root, "qs.Modules.ControlCenter.Widgets", {
        "CcTileActions": "import QtQuick\nItem { property var actions }",
        "CcDurationActions": "import QtQuick\nItem { signal selected(int minutes) }",
        "AudioSliderRow": "import QtQuick\nItem { property var node; property bool isInput; property real maxVolume; property bool playFeedback; property bool interactive }",
        "CcAudioDevices": "import QtQuick\nItem { property bool isInput }",
    })
    module(root, "qs.Modules.ControlCenter.Components", {
        "CcEditChrome": """import QtQuick
Item {
    property var widgetData; property Item passthrough; property bool dragging; property bool resizing
    property real cornerRadius; property string sizeText
    signal resizeStarted(real px, real py)
    signal resizeMoved(real px, real py)
    signal resizeEnded()
    signal resizeCanceled()
    signal removeRequested()
    signal configRequested(var anchor)
}""",
    })
    module(root, "qs.Services", {
        "BlurService": singleton("property bool enabled: false"),
        "BatteryService": singleton("property var bluetoothDevices: []"),
        "MprisController": singleton("property var activePlayer: null"),
        "BluetoothService": singleton("""
    property bool available: true
    property bool connecting: false
    property QtObject adapter: QtObject { property bool enabled; property var devices: ({values: []}) }
    function toggleBluetooth() { adapter.enabled = !adapter.enabled }
"""),
        "NightModeService": singleton("""
    property bool nightModeEnabled
    property bool automationAvailable: true
    function toggleNightMode() { nightModeEnabled = !nightModeEnabled }
"""),
        "AudioService": singleton("""
    property QtObject source: QtObject {
        property string description: "Microphone"
        property QtObject audio: QtObject { property real volume: 0.50; property bool muted }
    }
    property int sinkMaxVolume: 100
    property string sinkVolumeIconName: "speaker"
    property QtObject sink: QtObject {
        property string description: "Speaker"
        property QtObject audio: QtObject { property real volume: 0.65; property bool muted }
    }
"""),
    })
    shutil.copyfile(HERE / "Theme.qml", root / "qs/Common/Theme.qml")
    module(root, "qs.Common", {
        "I18n": singleton("property bool isRtl: false; function tr(s) { return s }"),
        "PopoutMetrics": singleton("property int contentPadding: 16; property int editOverflow: 8"),
        "Ref": "import QtQuick\nQtObject { property var service }",
        "CacheData": singleton("property var bluetoothDevicePins: ({})"),
        "SessionData": singleton("""
    property bool doNotDisturb
    property int doNotDisturbUntil: 0
    property int nightModeTemperature: 3500
    function setDoNotDisturb(value) { doNotDisturb = value }
"""),
        "SettingsData": singleton("""
    enum AnimationSpeed { None, Short }
    property int controlCenterColumns: 6
    property real controlCenterIconScale: 1
    property bool reduceMotion: true
    property bool enableRippleEffects: false
    property var controlCenterWidgets: []
"""),
    })


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("qml", type=Path, help="DMS 包内的 share/quickshell/dms")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--baseline", action="store_true", help="原样验证输入，跳过候选补丁")
    mode.add_argument("--focus-only", action="store_true", help="输入已含圆角与动效补丁，仅追加焦点补丁")
    parser.add_argument("--output", type=Path, required=True, help="预览图目录")
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=HERE) as tmp:
        root = Path(tmp)
        prepare(args.qml.resolve(), root, output)
        if not args.baseline:
            patches = ("focus.patch",) if args.focus_only else ("tile.patch", "motion.patch", "focus.patch")
            for patch in patches:
                subprocess.run(["patch", "--batch", "--forward", "--fuzz=0", "-p1",
                                "-i", HERE / patch], cwd=root / "qs", check=True)
        env = dict(HOME=tmp, XDG_RUNTIME_DIR=tmp, QT_QPA_PLATFORM="offscreen",
                   QT_QUICK_BACKEND="software", QT_SCALE_FACTOR=os.getenv("QT_SCALE_FACTOR", "1"))
        runner = os.getenv("QMLTESTRUNNER") or shutil.which("qmltestrunner")
        if not runner:
            parser.error("需要 Qt 6 qmltestrunner")
        imports = Path(runner).resolve().parents[1] / "lib/qt-6/qml"
        result = subprocess.run([runner, "-import", str(imports), "-import", tmp, "-input", tmp],
                                env=env, cwd=tmp, timeout=30)
        raise SystemExit(result.returncode)


if __name__ == "__main__":
    main()
