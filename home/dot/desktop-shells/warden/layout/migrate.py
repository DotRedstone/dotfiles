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


def bar_layout(bar, target):
    if (
        not bar
        or bar.get("position") != 0
        or bar.get("visible") is False
        or bar.get("island")
        or bar.get("dot")
    ):
        return False
    entries = {}
    for side, expected in OLD_BAR.items():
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

    if entries["focusedWindow"].get("focusedWindowSize") != 1:
        return False
    # 只取新版的排序与占位策略，保留原组件对象内的隐私、插件和显示选项。
    if sorted(w["id"] for side in OLD_BAR for w in target[side]) != sorted(entries):
        raise ValueError("预设组件已变化，需复核迁移")
    for side in OLD_BAR:
        bar[side] = []
        for model in target[side]:
            item = entries[model["id"]]
            for key in ("overflowMode", "overflowPriority", "focusedWindowSize"):
                if key in model and item.get(key) != model[key]:
                    print(f"{model['id']}.{key} → {model[key]}")
                    item[key] = model[key]
            bar[side].append(item)
        print(side, "→", " ".join(item["id"] for item in bar[side]))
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
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--apply", metavar="PLAN")
    mode.add_argument("--rollback", metavar="PLAN")
    args = parser.parse_args()
    path = args.path
    if path.suffix != ".json":
        parser.error("仅接受显式指定的 .json 文件")
    os.umask(0o077)
    raw = read_regular(path)
    selected = args.bar or args.center or args.dock
    if args.rollback is not None:
        if selected or not re.fullmatch("[a-f0-9]{64}", args.rollback):
            parser.error("回退只接受原计划摘要")
        old = read_regular(path.with_name(path.name + ".bak." + args.rollback))
        if digest(old, raw) != args.rollback:
            raise ValueError("备份或迁移结果已变，拒绝覆盖后续编辑")
        replace(path, raw, old)
        print("已逐字节还原，保留备份")
        return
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
