"""在 DMS 的安装副本中替换公共组件的视觉实现，保留类型路径与交互接口。"""

from pathlib import Path
import re
import shutil
import sys


ROOT = Path(sys.argv[1])
COMMON = ROOT / "DCommon/Common"
WIDGETS = ROOT / "DCommon/Widgets"


def edit(path, edits):
    source = path.read_text()
    for old, new, *expected in edits:
        if source.count(old) != (expected[0] if expected else 1):
            raise ValueError(f"{path}: 匹配数量错误 {old!r}，请检查上游组件")
        source = source.replace(old, new)
    path.write_text(source)


def bindings(path, defaults, owner):
    # 只包裹单行属性初值。显式赋值、别名、信号及其处理逻辑继续由调用方控制。
    source = path.read_text()
    edits = []
    for name, role in defaults.items():
        pattern = rf"^    (?:readonly )?property \w+ {name}: (.+)$"
        matches = list(re.finditer(pattern, source, re.MULTILINE))
        if len(matches) != 1:
            raise ValueError(f"{path}: 无法唯一定位属性 {name}")
        match = matches[0]
        original = match[1]
        if original.endswith("{"):
            raise ValueError(f"{path}: {name} 已不是单行属性")
        prefix = match[0][:-len(original)]
        edits.append((match[0], f"{prefix}{owner}?.{role} ?? ({original})"))
    edit(path, edits)


shutil.copyfile(Path(__file__).with_name("WardenStyle.qml"), COMMON / "WardenStyle.qml")

# 新版布局有独立开关。既有的三段浮岛片段没有这个键，仍可直接升级。
edit(ROOT / "Common/settings/SettingsSpec.js", [
    ("var LOCAL_SPEC = {", "var LOCAL_SPEC = {\n    wardenUiEnabled: { def: null },"),
])
edit(ROOT / "Common/SettingsData.qml", [
    ("    property var barConfigs:", """    property var wardenUiEnabled: Spec.SPEC.wardenUiEnabled.def
    property var barConfigs:"""),
])
theme = ROOT / "Common/Theme.qml"
style = COMMON / "Style.qml"
edit(theme, [
    ("    id: root\n", """    id: root

    readonly property DCommon.WardenStyle wardenTokens: DCommon.WardenStyle { palette: root }
    readonly property var warden: typeof SettingsData !== "undefined"
        && (SettingsData.wardenUiEnabled ?? SettingsData.barConfigs?.some(bar => bar?.wardenIslands === true))
        ? wardenTokens : null
"""),
    ("SettingsData.hostSurfaceCustomColor, surface)",
     "SettingsData.hostSurfaceCustomColor, warden?.hostSurface ?? surface)"),
    ("value: root.currentThemeData.onSelectedContainer ||",
     "value: root.warden ? root.warden.selectedText : root.currentThemeData.onSelectedContainer ||"),
    ("? compositorRadiusOverride : cornerRadiusL",
     "? compositorRadiusOverride : (warden?.windowRadius ?? cornerRadiusL)"),
])
edit(style, [
    ("    property var theme: null", """    property var theme: null
    readonly property var warden: theme?.warden ?? null"""),
])
roles = (
    "cornerRadiusM cornerRadiusL cornerRadiusLIncreased groupedListOuterRadius groupedListInnerRadius "
    "stateLayerHover stateLayerFocus stateLayerPressed stateLayerDrag selectedContainer fontWeightMedium "
    "sliderHandleWidth sliderHandleWidthPressed sliderHandleGap sliderTrackHeight "
    "switchThumbUnselected switchOutlineWidth"
).split()
bindings(theme, {name: name for name in roles}, "warden")
# Style 在本地计算字重和按钮轮廓，其余公共属性已经委托给 Theme。
bindings(style, {"fontWeightMedium": "fontWeightMedium"}, "warden")
for path in (theme, style):
    edit(path, [
        ("        return Shape.buttonRadius(", """        if (warden)
            return warden.buttonRadius(width, height, sizeHeight, pressed, round);
        return Shape.buttonRadius("""),
    ])

# qs.Widgets 的 Dank* 兼容类型继承下列实现，不能另建一套不同的基类。
for component, defaults in {
    "DCard": {"restRadius": "cardRadius"},
    "DTextField": {"cornerRadius": "fieldRadius", "backgroundColor": "fieldSurface"},
    "DTextEdit": {"cornerRadius": "fieldRadius", "backgroundColor": "fieldSurface"},
    "DDropdown": {"triggerRadius": "fieldRadius", "menuItemRadius": "menuItemRadius",
                  "backgroundColor": "fieldSurface"},
    "DFilterChips": {"chipRadius": "chipRadius"},
    "DSlider": {"trackColor": "selectedContainer", "trackTextColor": "selectedText"},
}.items():
    bindings(WIDGETS / f"{component}.qml", defaults, "Style.warden")

edit(WIDGETS / "DCard.qml", [
    ("property real bodyRadius: restRadius", """property real bodyRadius: Style.warden && acceptsInput && input.pressed && Style.shapeMorph
        ? Math.min(restRadius, Style.warden.chipRadius) : restRadius"""),
])
edit(WIDGETS / "DIcon.qml", [
    ("property int weight: filled ? 500 : 400", """property int weight: Style.warden ? (filled ? Style.warden.filledIconWeight : Style.warden.iconWeight)
                                     : (filled ? 500 : 400)"""),
])
edit(WIDGETS / "StyledText.qml", [
    ("font.pixelSize: Appearance.fontSize.normal",
     "font.pixelSize: Style.warden ? Style.fontSizeMedium : Appearance.fontSize.normal"),
])
edit(WIDGETS / "DToggle.qml", [
    ("""        radius: Style.fullRadius(width, height)

        color: {""", """        radius: Style.warden && !toggle.checked
            ? Math.min(height / 2, Style.warden.switchRestRadius) : Style.fullRadius(width, height)

        Behavior on radius {
            enabled: !!Style.warden && !Style.reduceMotion && Style.currentAnimationSpeed !== Style.AnimationSpeed.None
            DAnim {
                duration: Style.expressiveDurations.expressiveFastSpatial
                easing.bezierCurve: Style.expressiveCurves.expressiveEffects
            }
        }

        color: {"""),
])
edit(WIDGETS / "DFilterChips.qml", [
    ("selected ? Style.onSecondaryContainer :", "selected ? (Style.warden?.selectedText ?? Style.onSecondaryContainer) :"),
    ("enabled ? Style.secondaryContainer :", "enabled ? (Style.warden?.selectedContainer ?? Style.secondaryContainer) :"),
    ("radius: root.chipRadius", """radius: Style.warden && selected && root.chipRadius === Style.warden.chipRadius
                ? Style.fullRadius(width, height) : root.chipRadius"""),
    ("Behavior on radius {\n                enabled: Style.currentAnimationSpeed",
     "Behavior on radius {\n                enabled: (!Style.warden || !Style.reduceMotion) && Style.currentAnimationSpeed"),
])
edit(WIDGETS / "DTabBar.qml", [
    ("                radius: Style.cornerRadiusM",
     '                radius: Style.warden ? Style.fullRadius(width, height) : Style.cornerRadiusM\n'
     '                color: Style.warden && isActive ? Style.selectedContainer : "transparent"'),
    ("tabItem.isActive ? Style.primary : Style.onSurfaceVariant",
     "tabItem.isActive ? (Style.warden?.selectedText ?? Style.primary) : Style.onSurfaceVariant", 2),
])
for component, role in (("DDetailChip", "chipRadius"), ("DTooltipV2", "tooltipRadius")):
    token = "S" if component == "DDetailChip" else "XS"
    edit(WIDGETS / f"{component}.qml", [
        (f"radius: Style.cornerRadius{token}", f"radius: Style.warden?.{role} ?? Style.cornerRadius{token}"),
    ])

# 原生右键菜单在 qs.Widgets 中独立绘制，与下拉框和列表共享选中态。
menu = ROOT / "Widgets/DContextMenu.qml"
bindings(menu, {"itemRadius": "menuItemRadius"}, "Theme.warden")
edit(menu, [
    ("selected ? Theme.onTertiaryContainer :", "selected ? (Theme.warden?.selectedText ?? Theme.onTertiaryContainer) :"),
    ("selected ? Theme.tertiaryContainer :", "selected ? (Theme.warden?.selectedContainer ?? Theme.tertiaryContainer) :"),
])
