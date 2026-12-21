"""首次启动时生成可编辑的 DMS 配置片段，保留原始设置。"""

import argparse
import json
import os
from pathlib import Path
import sys
import tempfile


LAYOUT = Path(__file__).with_name("layout.json")
SECTIONS = ("leftWidgets", "centerWidgets", "rightWidgets")


def widget_id(widget):
    return widget if isinstance(widget, str) else widget["id"]


def customize_bar(bar, style):
    # 沿用已有组件的选项，第三方插件留在原分区。
    old = {widget_id(w): w for side in SECTIONS for w in bar.get(side, [])}
    for side in SECTIONS:
        widgets = style[side]
        for i, widget in enumerate(widgets):
            previous = old.get(widget_id(widget))
            if isinstance(previous, dict):
                widgets[i] = {**previous, **widget} if isinstance(widget, dict) else previous
        widgets.extend(w for w in bar.get(side, []) if widget_id(w).startswith("plugin_"))
    # 新版样式包含示例栏的身份和屏幕分配，已有栏位仍由用户管理。
    for key in ("id", "name", "position", "enabled", "visible", "screenPreferences",
                "showOnLastDisplay", "autoHide", "hideOnFullscreen"):
        if key in bar:
            style.pop(key, None)
    bar.update(style)


def create_profile(directory, target):
    settings = {}
    for path in [directory / "settings.json", *sorted(target.parent.glob("*.json"))]:
        if path.exists():
            data = json.loads(path.read_text())
            if not isinstance(data, dict):
                raise ValueError(f"Expected a JSON object in {path}")
            settings.update(data)

    profile = json.loads(LAYOUT.read_text())
    # 只合并媒体样式，保留仪表盘和播放器的其他偏好。
    dashboard = settings.get("dashOptions", {})
    dashboard.setdefault("media", {}).update(profile["dashOptions"]["media"])
    profile["dashOptions"] = dashboard
    bars = settings.get("barConfigs", [{
        "id": "default", "name": "Warden", "enabled": True, "visible": True,
        "screenPreferences": ["all"], "showOnLastDisplay": True,
        "hideOnFullscreen": True, "scrollEnabled": True, "scrollYBehavior": "workspace",
    }])
    for bar in bars:
        if (bar.get("enabled", True) and bar.get("position", 0) == 0
                and not bar.get("island") and not bar.get("dot")):
            customize_bar(bar, profile["barConfigs"][0])
            profile["barConfigs"] = bars
            break
    else:
        # 侧栏、底栏和独立岛只应用公共样式，不创建或替换用户的栏位。
        del profile["barConfigs"], profile["frameEnabled"]
    for tile in settings.get("controlCenterWidgets", []):
        if isinstance(tile, dict) and widget_id(tile).startswith(("plugin_", "builtin_")):
            # 由 DMS 在新布局下方为插件重新分配位置。
            profile["controlCenterWidgets"].append(
                {k: v for k, v in tile.items() if k not in ("row", "col", "group")}
            )

    # 文件写完后才加入配置目录，避免覆盖其他进程刚创建的配置。
    with tempfile.NamedTemporaryFile(dir=target.parent, mode="w") as tmp:
        json.dump(profile, tmp, ensure_ascii=False, indent=2)
        tmp.write("\n")
        tmp.flush()
        os.link(tmp.name, target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("init", "on", "off", "status"))
    action = parser.parse_args().action
    config = os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config"
    directory = Path(config) / "dms"
    active = directory / "config.d" / "90-warden-md3.json"
    disabled = active.with_suffix(".json.disabled")
    if active.is_symlink() or disabled.is_symlink() or (active.exists() and disabled.exists()):
        raise ValueError(f"Conflicting profile files in {active.parent}")
    if action == "init" and (active.exists() or disabled.exists()):
        return
    if action == "off" and active.is_file():
        active.rename(disabled)
    elif action == "on" and disabled.is_file():
        disabled.rename(active)
    elif action != "status" and not active.exists() and not disabled.exists():
        active.parent.mkdir(parents=True, exist_ok=True)
        create_profile(directory, disabled if action == "off" else active)
    if active.is_file():
        print(f"on  {active}")
    elif disabled.is_file():
        print(f"off  {disabled}")
    else:
        print("uninitialized")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, TypeError, AttributeError, KeyError) as error:
        sys.exit(f"warden-md3: {error}")
