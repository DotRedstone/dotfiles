"""在 DMS 的安装副本中替换公共组件的视觉实现，保留类型路径与交互接口。"""

import json
from pathlib import Path
import re
import shutil
import sys

import plugin_controls


ROOT = Path(sys.argv[1])
COMMON = ROOT / "DCommon/Common"
WIDGETS = ROOT / "DCommon/Widgets"


def widget_api():
    # 上游使用四空格缩进。比较根对象的声明，不比较默认值或内部子控件。
    declaration = re.compile(
        r"^    (?:(?:readonly|required|default) )?"
        r"(?:property [\w<>.]+ \w+|signal \w+.*|function \w+\(.*?\))", re.MULTILINE
    )
    api = {}
    for folder in (WIDGETS, ROOT / "Widgets", ROOT / "Modules/Plugins"):
        for path in folder.glob("*.qml"):
            api[path.relative_to(ROOT)] = set(declaration.findall(path.read_text()))
    return api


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


original_api = widget_api()
source = Path(__file__).parent
shutil.copyfile(source / "WardenStyle.qml", COMMON / "WardenStyle.qml")
settings = ROOT / "Modules/Settings"
shutil.copyfile(source / "WardenSettings.qml", settings / "WardenSettings.qml")
edit(settings / "ThemeSurfacesTab.qml", [
    ('    SettingsCard {\n        tab: "theme"\n        title: I18n.tr("Appearance")',
     '    WardenSettings {}\n\n    SettingsCard {\n        tab: "theme"\n        title: I18n.tr("Appearance")'),
])

# 设置搜索依赖随上游源码发布的静态索引，单独注册界面控件还不能搜到它。
edit(ROOT / "Services/SettingsSearchService.qml", [
    ("readonly property var conditionMap: ({", """readonly property var conditionMap: ({
            "wardenAvailable": () => Theme.wardenAvailable,"""),
])
index = ROOT / "translations/settings_search_index.json"
entries = json.loads(index.read_text())
appearance, = (entry for entry in entries if entry["section"] == "surfaceAppearance")
entries.append({
    **appearance, "section": "wardenAppearance", "label": "Warden UI", "icon": "palette",
    "conditionKey": "wardenAvailable",
    "keywords": ["warden", "md3", "monet", "islands", "plugins", "浮岛", "莫奈", "插件样式", "字重"],
})
index.write_text(json.dumps(entries, ensure_ascii=False))

labels = {
    "Use Warden controls across the desktop and plugins": ("统一桌面和插件样式", "統一桌面和外掛樣式"),
    "Keep the bar and control center layout when disabled.": ("关闭后保留顶栏和控制中心布局。", "關閉後保留頂欄和控制中心配置。"),
    "Selection color": ("选中项配色", "選取項目配色"),
    "Use a wallpaper color for tabs, menus and sliders.": ("标签、菜单和滑块随壁纸取色。", "分頁、選單和滑桿依桌布取色。"),
    "Tertiary color": ("第三色", "第三色"),
    "Bolder labels and icons": ("加粗标签和图标", "加粗標籤和圖示"),
    "Bar island opacity": ("顶栏浮岛不透明度", "頂欄浮島不透明度"),
}
for i, locale in enumerate(("zh_CN", "zh_TW")):
    catalog = ROOT / f"translations/poexports/{locale}.json"
    translations = json.loads(catalog.read_text())
    for term, pair in labels.items():
        translations.setdefault(term, {}).setdefault(term, pair[i])
    catalog.write_text(json.dumps(translations, ensure_ascii=False))

# 新版布局有独立开关。既有的三段浮岛片段没有这个键，仍可直接升级。
edit(ROOT / "Common/settings/SettingsSpec.js", [
    ("var LOCAL_SPEC = {", """var LOCAL_SPEC = {
    wardenUiEnabled: { def: null },
    wardenSelectionRole: { def: "primary" },
    wardenStrongLabels: { def: true },
    wardenIslandOpacity: { def: 97 },"""),
])
edit(ROOT / "Common/SettingsData.qml", [
    ("    property var barConfigs:", """    property var wardenUiEnabled: Spec.SPEC.wardenUiEnabled.def
    property string wardenSelectionRole: Spec.SPEC.wardenSelectionRole.def
    property bool wardenStrongLabels: Spec.SPEC.wardenStrongLabels.def
    property int wardenIslandOpacity: Spec.SPEC.wardenIslandOpacity.def
    property var barConfigs:"""),
])
theme = ROOT / "Common/Theme.qml"
style = COMMON / "Style.qml"
edit(theme, [
    ("    id: root\n", """    id: root

    readonly property bool wardenHasIslands: SettingsData.barConfigs?.some(bar => bar?.wardenIslands === true) ?? false
    readonly property bool wardenAvailable: wardenHasIslands || SettingsData.wardenUiEnabled != null
    readonly property real wardenIslandAlpha: Math.max(60, Math.min(100, SettingsData.wardenIslandOpacity)) / 100
    readonly property DCommon.WardenStyle wardenTokens: DCommon.WardenStyle {
        palette: root
        selectionRole: SettingsData.wardenSelectionRole
        strongLabels: SettingsData.wardenStrongLabels
    }
    readonly property var warden: (SettingsData.wardenUiEnabled ?? wardenHasIslands) ? wardenTokens : null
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

plugin_controls.install(ROOT, edit)


updated_api = widget_api()
if "    property bool checked" not in original_api[Path("DCommon/Widgets/DToggle.qml")]:
    raise ValueError("无法识别 DToggle.checked，请核对上游接口和声明解析规则")
for path, declarations in original_api.items():
    missing = declarations - updated_api[path]
    if missing:
        raise ValueError(f"{path}: 组件声明丢失或变更 {sorted(missing)}")
print(f"保留 {len(original_api)} 个组件文件中的 {sum(map(len, original_api.values()))} 条声明")
