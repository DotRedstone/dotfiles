"""同步 Codex Desktop 的两套原生色板和默认字体，保留客户端管理的其他设置。"""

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
        colors = [palette[k] for k in ("accent", "ink", "surface")]
        colors.extend(palette["semanticColors"].values())
        if not all(re.fullmatch("#[0-9a-fA-F]{6}", c) for c in colors):
            raise ValueError("Codex 色板中有未渲染的颜色")
        current = desktop.setdefault(key, {})
        # 仅迁移旧版默认字体，保留在客户端自行选择的其他字体。
        fonts = current.setdefault("fonts", {})
        fonts.setdefault("code", "Maple Mono NF")
        if fonts.get("ui") in (None, "Inter"):
            fonts["ui"] = "Maple Mono NF"
        for name, value in palette.items():
            if current.get(name) != value:
                current[name] = value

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
