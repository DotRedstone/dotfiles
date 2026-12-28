"""从本地 MonetCraft-C 安装桌面资源，保留旧版本供回退。"""

import csv
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def rows(file):
    with file.open(encoding="utf-8") as stream:
        data = csv.reader(stream, delimiter="\t")
        next(data)
        yield from data


def install(source):
    fonts = source / "Fonts"
    table = {name: ord(char) for name, code, char in rows(fonts / "codepoints.tsv")
             if code == f"U+{ord(char):X}"}
    mappings = {"symbols": {}, "apps": {}, "desktop": {}}
    for alias, name, code in rows(fonts / "dms-names.tsv"):
        if table[name] != int(code[2:], 16):
            raise ValueError(name)
        mappings["symbols"][alias] = table[name]
    for name, _, code, char, aliases in rows(fonts / "desktop.tsv"):
        if table[name] != ord(char) or ord(char) != int(code[2:], 16):
            raise ValueError(name)
        mappings["desktop"][name] = ord(char)
        for alias in aliases.split(" / "):
            # 通用分类图标不能用单个应用的标志替代。
            if alias.lower() in {"applications-development", "system-file-manager"}:
                continue
            if alias and mappings["apps"].setdefault(alias.lower(), ord(char)) != ord(char):
                raise ValueError(alias)
    if not all(mappings.values()):
        raise ValueError("图标映射表为空")
    # 桌面状态字形优先。未提供扩展字形的版本仍使用原有 Material 映射。
    for alias, name in {
        "language_us": "mc_ime_en",
        "language_pinyin": "mc_ime_zh",
        "language_chinese_pinyin": "mc_ime_pinyin",
        "workspaces": "mc_niri_workspace",
    }.items():
        if name in table:
            mappings["symbols"][alias] = table[name]
    for alias, name in {
        "am-gui": "mc_antigravity_tools",
        "antigravity-manager": "mc_antigravity_tools",
        "antigravity manager": "mc_antigravity_tools",
        "remmina-icon": "mc_remmina",
        "telegramdesktop": "mc_telegram",
        "kdeconnectindicatordark": "mc_kdeconnect",
        "kdeconnectindicatorlight": "mc_kdeconnect",
        "kde connect": "mc_kdeconnect",
        "fcitx": "mc_fcitx5",
        "org.feeluown.mobile.nucleus.nucleusmainkt": "mc_fuoevolve",
    }.items():
        if name in table:
            mappings["apps"].setdefault(alias, table[name])
    data = json.dumps(mappings, ensure_ascii=False, sort_keys=True).encode()
    files = [fonts / f for f in ("MonetCraftSymbols-VF.ttf", "MonetCraftSolid.ttf", "codepoints.tsv")]
    files.append(source / "icons.tsv")
    yazi = fonts / "yazi.tsv"
    if yazi.is_file():
        seen = set()
        for group, key, name, code, char in rows(yazi):
            pair = (group, key.lower())
            if group not in {"files", "exts"} or not key or pair in seen:
                raise ValueError(pair)
            if table[name] != ord(char) or code != f"U+{ord(char):X}":
                raise ValueError(name)
            seen.add(pair)
        files.append(yazi)
    themes = [source / ("MonetCraft-" + mode) for mode in ("Dark", "Light")]
    digest = hashlib.sha256(data)
    for file in files:
        digest.update(file.read_bytes())
    for theme in themes:
        for file in [theme / "index.theme", *sorted(theme.rglob("*.svg"))]:
            digest.update(str(file.relative_to(source)).encode())
            digest.update(file.read_bytes())
    base = Path.home() / ".local/share/warden-monetcraft"
    base.mkdir(parents=True, exist_ok=True)
    target = base / digest.hexdigest()[:16]
    link = base / "current"
    if link.exists() and not link.is_symlink():
        raise FileExistsError(link)
    solid = base.parent / "fonts/MonetCraftSolid.ttf"
    if solid.is_symlink():
        if solid.readlink() != link / solid.name:
            raise FileExistsError(solid)
    elif solid.exists():
        raise FileExistsError(solid)
    with tempfile.TemporaryDirectory(dir=base) as tmp:
        stage = Path(tmp)
        if not target.exists():
            bundle = stage / "bundle"
            bundle.mkdir()
            for file in files:
                shutil.copyfile(file, bundle / file.name)
            for theme in themes:
                shutil.copytree(theme, bundle / theme.name)
                # 轻量版沿用管理器标志。图标包提供专用入口后优先保留原图。
                apps = bundle / theme.name / "scalable/apps"
                manager = apps / "am-gui.svg"
                tools = apps / "antigravity-tools.svg"
                if tools.is_file() and not manager.exists():
                    shutil.copyfile(tools, manager)
            (bundle / "map.json").write_bytes(data)
            bundle.rename(target)
        (stage / "current").symlink_to(target.name)
        os.replace(stage / "current", link)
    if not solid.is_symlink():
        solid.parent.mkdir(parents=True, exist_ok=True)
        solid.symlink_to(link / solid.name)
    # current 切换后 fonts 目录的时间戳不变，Fontconfig 仍可能复用旧版码位表。
    if cache := shutil.which("fc-cache"):
        subprocess.run([cache, "-f", str(solid.parent)], check=True)
    else:
        print(f"请刷新字体缓存：fc-cache -f {solid.parent}", file=sys.stderr)
    print(target)


if __name__ == "__main__":
    install(Path(sys.argv[1]))
