"""显式迁移单个 DMS 2 设置文件或活动片段。默认只预览，不读取其他配置。"""

import argparse
import hashlib
import json
import os
import re
import stat
import sys
import tempfile
from pathlib import Path

PRESET = Path(__file__).resolve().parents[1] / "layout.json"
OLD_BAR = {
    "leftWidgets": "launcherButton workspaceSwitcher focusedWindow githubHeatmapRevive music",
    "centerWidgets": "orcaStatus clock dankKDEConnect clipboard",
    "rightWidgets": "rclone easytier fcitx5Indicator systemTray cpuUsage memUsage notificationButton battery controlCenterButton",
}
OLD_CENTER = [
    "user",
    "settings",
    "power",
    "wifi",
    "bluetooth",
    "doNotDisturb",
    "nightMode",
    "brightnessSlider",
    "volumeSlider",
    "wardenMedia",
    "audioOutput",
    "audioInput",
    "battery",
    "darkMode",
    "idleInhibitor",
    "lock",
    "edit",
    "diskUsage",
    "runningApps",
    "builtin_vpn",
    "quickTiles",
    "plugin_easytier",
]

SIX_BAR = {
    "leftWidgets": "launcherButton workspaceSwitcher cpuUsage memUsage focusedWindow githubHeatmapRevive",
    "centerWidgets": "music clock dankKDEConnect dmsScreenshot",
    "rightWidgets": "orcaStatus rclone easytier fcitx5Indicator systemTray battery controlCenterButton notificationButton",
}
SIX_WIDTHS = {
    "user": 4, "settings": 1, "power": 1,
    "wifi": 3, "bluetooth": 3, "doNotDisturb": 3, "nightMode": 3,
    "brightnessSlider": 6.5, "volumeSlider": 6, "wardenMedia": 6,
    "audioOutput": 3, "audioInput": 3,
    "darkMode": 1, "idleInhibitor": 1, "lock": 1, "plugin_dmsScreenshot": 2, "edit": 1,
    "diskUsage": 1, "runningApps": 1, "builtin_vpn": 1, "quickTiles": 2, "plugin_easytier": 1,
}

# DMS 使用从零开始的 (row, col)。快捷组成员只保留 group，不占独立格。
SIX_POSITIONS = {
    "user": (0, 0), "settings": (0, 4), "power": (0, 5),
    "wifi": (1, 0), "bluetooth": (1, 3),
    "doNotDisturb": (2, 0), "nightMode": (2, 3),
    "brightnessSlider": (3, 0), "volumeSlider": (4, 0),
    "wardenMedia": (5, 0), "audioOutput": (8, 0), "audioInput": (8, 3),
    "darkMode": (9, 0), "idleInhibitor": (9, 1), "lock": (9, 2),
    "plugin_dmsScreenshot": (9, 3), "edit": (9, 5),
    "builtin_vpn": (10, 3), "quickTiles": (10, 0), "plugin_easytier": (10, 2),
}
SIX_MOVES = {
    "audioOutput": (5, 0), "audioInput": (5, 3),
    "darkMode": (6, 0), "idleInhibitor": (6, 1), "builtin_vpn": (6, 2),
    "plugin_easytier": (6, 3), "quickTiles": (6, 4),
    "plugin_dmsScreenshot": (7, 0), "lock": (7, 2), "edit": (7, 3),
    "wardenMedia": (8, 0),
}


def six_bar_target():
    # 使用原有截图入口，避免从八列首次预设引入剪贴板或插件设置。
    def direct(key):
        return {"id": key, "overflowMode": "bar"}

    return {
        "leftWidgets": [
            direct("launcherButton"),
            {"id": "workspaceSwitcher", "overflowPriority": 8},
            direct("fcitx5Indicator"),
            {"id": "focusedWindow", "focusedWindowSize": 0, "overflowPriority": 2},
            direct("dmsScreenshot"),
            {"id": "music", "overflowPriority": -4},
            {"id": "orcaStatus", "overflowPriority": 5},
            {"id": "dankKDEConnect", "overflowPriority": -3},
            {"id": "githubHeatmapRevive", "overflowPriority": -5},
            {"id": "cpuUsage", "overflowMode": "always"},
            {"id": "memUsage", "overflowMode": "always"},
        ],
        "centerWidgets": [direct("clock")],
        "rightWidgets": [
            direct("rclone"),
            direct("easytier"),
            {"id": "systemTray", "overflowPriority": -1},
            direct("notificationButton"),
            direct("battery"),
            direct("controlCenterButton"),
        ],
    }


def unique_object(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise ValueError("文件含重复键")
    return obj


def select(items, name):
    matches = [item for item in items if item.get("id") == name]
    if len(matches) == 1 and matches[0].get("enabled") is True:
        return matches[0]
    return None


def bar_layout(bar, target, source=OLD_BAR):
    if (
        not bar
        or bar.get("position") != 0
        or bar.get("visible") is False
        or bar.get("island")
        or bar.get("dot")
    ):
        return False
    entries = {}
    for side, expected in source.items():
        section = side.removesuffix("Widgets")
        if bar.get(section + "OverflowMode", "auto") != "auto" or section + "OverflowPosition" in bar:
            return False
        items = [{"id": w, "enabled": True} if isinstance(w, str) else w for w in bar.get(side, [])]
        if [w.get("id") for w in items] != expected.split():
            return False
        for item in items:
            if (
                item.get("enabled", True) is not True
                or item.get("overflowMode", "section") != "section"
                or item.get("overflowPriority", 0) != 0
            ):
                return False
            entries[item["id"]] = item

    size = entries["focusedWindow"].get("focusedWindowSize")
    if size != 1 or (source is SIX_BAR and isinstance(size, bool)):
        return False
    # 只取新版的排序与占位策略，保留原组件对象内的隐私、插件和显示选项。
    if sorted(w["id"] for side in source for w in target[side]) != sorted(entries):
        raise ValueError("预设组件已变化，需复核迁移")
    for side in source:
        bar[side] = []
        for model in target[side]:
            item = entries[model["id"]]
            for key in ("overflowMode", "overflowPriority", "focusedWindowSize"):
                if key in model and item.get(key) != model[key]:
                    print(f"{model['id']}.{key} → {model[key]}")
                    item[key] = model[key]
            bar[side].append(item)
        label = f"{side} {source[side]}" if source is SIX_BAR else side
        print(label, "→", " ".join(item["id"] for item in bar[side]))
    if source is SIX_BAR:
        print("标题上限 456 → 288，时钟独立居中，CPU 和内存移入左侧更多，热力图按空间收纳")
    else:
        print("标题上限 456 → 288，左侧更多收纳热力图、剪贴板、CPU 和内存，调整溢出顺序")
    return True


def center_layout(data, target):
    tiles = data.get("controlCenterWidgets", [])
    if data.get("controlCenterColumns") != 8 or [t.get("id") for t in tiles] != OLD_CENTER:
        return False
    old = {t["id"]: t for t in tiles}
    group = old["quickTiles"].get("instanceId")
    if not group or sorted(t["id"] for t in target) != sorted(old):
        return False
    for model in target:
        key = model["id"]
        tile = old[key]
        if (
            tile.get("enabled", True) is not True
            or "row" in tile
            or "col" in tile
            or tile.get("w") != (6 if key == "user" else model["w"])
            or tile.get("h") != model["h"]
            or tile.get("group") != (group if key in ("diskUsage", "runningApps") else None)
        ):
            return False
    old["user"]["w"] = 4
    for key in ("edit", "lock"):
        old[key].setdefault("small", True)
    data["controlCenterWidgets"] = [old[m["id"]] for m in target]
    print("控制中心 8 列，用户区 6 → 4，编辑与锁定移到首行并默认小号，音频设备紧随音量，媒体置底")
    return True


def matches_position(tile, expected):
    if expected is None:
        return "row" not in tile and "col" not in tile
    # Python 中布尔值可与 0、1 相等，不能只比较坐标对。
    row, col = tile.get("row"), tile.get("col")
    return type(row) is int and type(col) is int and (row, col) == expected


def six_center_layout(data, positioned=False):
    tiles = data.get("controlCenterWidgets", [])
    if data.get("controlCenterColumns") != 6 or [t.get("id") for t in tiles] != list(SIX_WIDTHS):
        return False
    old = {t["id"]: t for t in tiles}
    group = old["quickTiles"].get("instanceId")
    if not isinstance(group, str) or not group or sum(t.get("instanceId") == group for t in tiles) != 1:
        return False
    if positioned:
        disk = old["diskUsage"].get("instanceId")
        if not isinstance(disk, str) or not disk.strip() or sum(t.get("instanceId") == disk for t in tiles) != 1:
            return False
    for key, tile in old.items():
        if (
            tile.get("enabled", True) is not True
            or not matches_position(tile, SIX_POSITIONS.get(key) if positioned else None)
            or type(tile.get("w")) not in (int, float)
            or type(tile.get("h")) not in (int, float)
            or tile["w"] != SIX_WIDTHS[key]
            or tile["h"] != (3 if key == "wardenMedia" else 1)
            or tile.get("group") != (group if key in ("diskUsage", "runningApps") else None)
        ):
            return False
    # 6.5 是有效半列步长。DMS 按当前列数限制显示宽度，保留原始尺寸。
    order = [
        "user", "settings", "power",
        "wifi", "bluetooth", "doNotDisturb", "nightMode",
        "brightnessSlider", "volumeSlider", "audioOutput", "audioInput",
        "darkMode", "idleInhibitor", "builtin_vpn", "plugin_easytier",
        "quickTiles", "diskUsage", "runningApps",
        "plugin_dmsScreenshot", "lock", "edit", "wardenMedia",
    ]
    if sorted(order) != sorted(old):
        raise ValueError("六列目标组件已变化，需复核迁移")
    if positioned:
        print("原版六列定位迁移 (row, col)，坐标从 0 开始，快捷组成员不单独定位")
        for key, target in SIX_MOVES.items():
            print(f"{key} {SIX_POSITIONS[key]} → {target}")
            old[key]["row"], old[key]["col"] = target
    data["controlCenterWidgets"] = [old[key] for key in order]
    print("控制中心 6 列，亮度保存 6.5、显示 6，音频紧随音量，媒体置底，保留快捷组和各项尺寸")
    print("controlCenterWidgets", " ".join(old), "→", " ".join(order))
    return True


def merge_dock(dock):
    if (
        not dock
        or dock.get("separatePinnedAndRunningApps") is not True
        or dock.get("wardenMatchPinnedApps") is False
    ):
        return False
    # appsDock 可用单独的 options 覆盖 Dock。遇到覆盖或多个实例时不推断目标。
    widgets = dock.get("widgets", ["appsDock"])
    widgets = [{"widgetId": w} if isinstance(w, str) else w for w in widgets]
    apps = [w for w in widgets if w.get("widgetId", w.get("id")) == "appsDock"]
    if len(apps) != 1 or apps[0].get("enabled", True) is not True:
        return False
    if {"separatePinnedAndRunningApps", "wardenMatchPinnedApps"} & apps[0].get("options", {}).keys():
        return False
    dock.update(separatePinnedAndRunningApps=False, wardenMatchPinnedApps=True)
    print("Dock 合并固定与运行项，启用微信与 Zen 的固定项匹配（需 dock.patch），保留 groupByApp")
    return True


def migrate(data, args):
    if args.six:
        if data.get("controlCenterColumns", 6) != 6:
            raise ValueError("六列迁移与文件列数不符")
        if args.bar:
            bar = select(data.get("barConfigs", []), args.bar)
            if (
                not bar
                or bar.get("widgetStyle") != "pills"
                or bar.get("barLengthMode", "full") != "full"
                or not bar_layout(bar, six_bar_target(), SIX_BAR)
            ):
                raise ValueError("未匹配启用的六列原版顶栏，取消整次迁移")
        if args.center and not six_center_layout(data, args.positioned):
            raise ValueError("六列控制中心的顺序、尺寸、分组、坐标或启用状态不符，取消整次迁移")
        print("保留屏幕分配、停用栏、隐私选项和 Dock 固定项分离设置")
        return
    preset = json.loads(PRESET.read_text())
    if args.bar and not bar_layout(
        select(data.get("barConfigs", []), args.bar), preset["barConfigs"][0]
    ):
        print("跳过顶栏，未匹配启用的原版顶栏或已有自定义布局")
    if args.center and not center_layout(data, preset["controlCenterWidgets"]):
        print("跳过控制中心，布局、分组、坐标或启用状态已变化")
    if args.dock and not merge_dock(select(data.get("dockConfigs", []), args.dock)):
        print("跳过 Dock，未匹配单个启用且分离固定项的应用栏")


def read_regular(path):
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1 or info.st_uid != os.getuid():
        raise ValueError("仅支持当前用户所有的独立普通文件")
    return path.read_bytes()


def digest(before, after):
    return hashlib.sha256(before + b"\0" + after).hexdigest()


def replace(path, before, after, backup=None):
    # 必须在没有其他写入者时使用。临时文件和备份均不以 .json 结尾。
    with tempfile.TemporaryDirectory(dir=path.parent) as staging:
        name = Path(staging) / "layout.tmp"
        with name.open("xb") as out:
            out.write(after)
            out.flush()
            os.fsync(out.fileno())
        if backup:
            with backup.open("xb") as out:
                out.write(before)
                out.flush()
                os.fsync(out.fileno())
        if read_regular(path) != before:
            raise ValueError("源文件已变化，拒绝覆盖")
        name.replace(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path)
    parser.add_argument("--bar", metavar="ID")
    parser.add_argument("--center", action="store_true")
    parser.add_argument("--dock", metavar="ID")
    parser.add_argument("--six", action="store_true", help="仅迁移匹配的六列布局，与 --bar 或 --center 使用")
    parser.add_argument("--positioned", action="store_true", help="仅匹配原版六列固定坐标，须与 --six --center 使用")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--apply", metavar="PLAN")
    mode.add_argument("--rollback", metavar="PLAN")
    args = parser.parse_args()
    if args.positioned and not (args.six and args.center):
        parser.error("--positioned 仅适用于 --six --center")
    path = args.path
    if path.suffix != ".json":
        parser.error("仅接受显式指定的 .json 文件")
    os.umask(0o077)
    raw = read_regular(path)
    selected = args.bar or args.center or args.dock
    if args.rollback is not None:
        if selected or args.six or not re.fullmatch("[a-f0-9]{64}", args.rollback):
            parser.error("回退只接受原计划摘要")
        old = read_regular(path.with_name(path.name + ".bak." + args.rollback))
        if digest(old, raw) != args.rollback:
            raise ValueError("备份或迁移结果已变，拒绝覆盖后续编辑")
        replace(path, raw, old)
        print("已逐字节还原，保留备份")
        return
    if args.six and (args.dock is not None or args.bar == "" or not (args.bar or args.center)):
        parser.error("--six 仅支持 --bar ID 和/或 --center，保持 Dock 不变")
    if not selected:
        parser.error("指定 --bar ID、--center 或 --dock ID")
    data = json.loads(raw, object_pairs_hook=unique_object)
    before = json.dumps(data, allow_nan=False)
    migrate(data, args)
    if json.dumps(data) == before:
        if args.apply is not None:
            raise ValueError("计划不再适用")
        print("无变动")
        return
    result = (json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode()
    plan = digest(raw, result)
    if args.apply is None:
        print("预览，未写入。PLAN", plan)
        return
    if args.apply != plan:
        raise ValueError("源文件或计划已变，请重新预览")
    replace(path, raw, result, path.with_name(path.name + ".bak." + plan))
    print("已备份并应用。回退参数 --rollback", plan)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, TypeError, KeyError, AttributeError) as error:
        sys.exit(f"warden-layout: {error}")
