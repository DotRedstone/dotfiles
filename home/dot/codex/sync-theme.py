"""仅更新 Codex Desktop 已选自定义色板中的受管颜色。"""

import json
import os
from pathlib import Path
import re
import tempfile
import tomllib

import tomlkit


def sync(home):
    path = home / ".codex/config.toml"
    if not path.is_file() or path.is_symlink():
        return
    original = path.read_bytes()
    document = tomlkit.parse(original.decode())
    desktop = document.get("desktop")
    if desktop is None:
        return
    palettes = json.loads((home / ".cache/dms/codex-palettes.json").read_text())
    keys = {"appearanceLightChromeTheme", "appearanceDarkChromeTheme"}
    if palettes.keys() != keys:
        raise ValueError("Codex 色板不完整")
    for key, palette in palettes.items():
        colors = {k: palette[k] for k in ("accent", "ink", "surface")}
        semantic = {k: palette["semanticColors"][k] for k in ("diffAdded", "diffRemoved", "skill")}
        if not all(re.fullmatch("#[0-9a-fA-F]{6}", c) for c in (*colors.values(), *semantic.values())):
            raise ValueError("Codex 色板中有未渲染的颜色")
        # 与窗口监听使用相同的选择条件，不创建主题或替换整个语义色表。
        current = desktop.get(key)
        if not isinstance(current, dict) or current.get("accentSource") != "custom":
            continue
        for target, values in ((current, colors), (current.setdefault("semanticColors", {}), semantic)):
            for name, value in values.items():
                if target.get(name) != value:
                    target[name] = value

    # 保留注释、项目和工具配置。若客户端同时保存，等下一次取色再同步。
    updated = tomlkit.dumps(document).encode()
    if original == updated:
        return
    old = tomllib.loads(original.decode())
    new = tomllib.loads(updated.decode())
    for key in keys:
        old["desktop"].pop(key, None)
        del new["desktop"][key]
    if old != new:
        raise ValueError("发现外观以外的配置变化")
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        tmp = Path(f.name)
        f.write(updated)
    try:
        if path.read_bytes() == original:
            os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)


if __name__ == "__main__":
    sync(Path.home())
