"""把 Warden 外观页加入 DMS 的设置搜索与翻译目录。"""

import json
import sys
from pathlib import Path

ROOT = Path(sys.argv[1])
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
