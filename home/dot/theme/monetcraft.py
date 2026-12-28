"""将 Matugen 色板应用到本地 MonetCraft 主题，仅刷新当前明暗变体。"""

import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile


# 仅替换标注了颜色角色的属性，保留 none、透明度和多层轮廓。
PAINT = re.compile(r'\b(fill|stroke)="#[\da-fA-F]{6}" data-mc-\1="([a-z_]+)"')


# 旧包的应用标志仅存在于本地字体。新版一旦提供对应的 SVG，优先沿用原图。
APP_ICONS = {
    "mc_wechat": ("wechat", "com.tencent.wechat", "wechat-uos", "WeChatAppEx"),
    "mc_qq": ("qq", "com.qq.QQ", "linuxqq"),
    "mc_orca": ("orca-ide",),
    "mc_fuoevolve": ("fuoevolve",),
}


def add_app_icons(bundle, stage, colors, missing):
    if not missing:
        return
    font = bundle / "MonetCraftSolid.ttf"
    mapping = bundle / "map.json"
    bg, fg = colors.get("primary_container"), colors.get("on_primary_container")
    if not (font.is_file() and mapping.is_file()
            and all(isinstance(c, str) and re.fullmatch(r"#[a-fA-F0-9]{6}", c) for c in (bg, fg))):
        return

    from fontTools.pens.svgPathPen import SVGPathPen
    from fontTools.ttLib import TTFont

    codes = json.loads(mapping.read_text()).get("desktop", {})
    apps = stage / "scalable/apps"
    with TTFont(font) as face:
        glyphs = face.getGlyphSet()
        cmap = face.getBestCmap()
        em = face["head"].unitsPerEm
        for symbol, names in APP_ICONS.items():
            glyph = cmap.get(codes.get(symbol))
            if not glyph or not missing.intersection(names):
                continue
            pen = SVGPathPen(glyphs)
            glyphs[glyph].draw(pen)
            path = pen.getCommands()
            if not path:
                continue
            apps.mkdir(parents=True, exist_ok=True)
            svg = (
                '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">'
                f'<rect x="1" y="1" width="62" height="62" rx="20" fill="{bg}" data-mc-fill="primary_container"/>'
                f'<path transform="translate(10 54) scale({44/em} {-44/em})" '
                f'fill="{fg}" data-mc-fill="on_primary_container" d="{path}"/></svg>'
            )
            for name in missing.intersection(names):
                (apps / f"{name}.svg").write_text(svg)

    index = stage / "index.theme"
    text = index.read_text()
    if apps.is_dir() and "[scalable/apps]" not in text:
        text = text.replace("Directories=", "Directories=scalable/apps,", 1)
        index.write_text(text + "\n[scalable/apps]\nSize=64\nContext=Applications\nType=Scalable\nMinSize=8\nMaxSize=512\n")


def sync_with_status(colors):
    data = Path.home() / ".local/share"
    bundle = (data / "warden-monetcraft/current").resolve()
    variant = "Light" if colors.get("mode") == "light" else "Dark"
    source = bundle / f"MonetCraft-{variant}"
    if not (source / "index.theme").is_file():
        return "Papirus-" + variant, False

    def recolor(match):
        value = colors.get(match[2])
        if not isinstance(value, str) or not re.fullmatch(r"#[a-fA-F0-9]{6}", value):
            return match[0]
        return f'{match[1]}="{value}" data-mc-{match[1]}="{match[2]}"'

    cache = data / "warden-monetcraft/rendered"
    icons = data / "icons"
    for path in (cache, icons):
        path.mkdir(parents=True, exist_ok=True)
    alias = icons / "MonetCraft-Warden"
    theme = icons / (alias.name + "-" + variant)
    # 渲染规则更新时不能复用旧图标缓存。
    digest = hashlib.sha256(Path(__file__).read_bytes())
    digest.update(json.dumps([bundle.name, colors], sort_keys=True).encode())
    signature = digest.hexdigest()
    with (cache / ".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        for link in (theme, alias):
            if link.is_symlink():
                if link.readlink().parent != cache:
                    raise FileExistsError(link)
            elif link.exists():
                raise FileExistsError(link)
        old = theme.readlink() if theme.is_symlink() else None
        target = cache / (variant + "-" + signature)
        changed = not target.exists()
        if changed:
            with tempfile.TemporaryDirectory(dir=cache) as tmp:
                stage = Path(tmp) / "theme"
                stage.mkdir()
                index = (source / "index.theme").read_text()
                index = re.sub(r"(?m)^Inherits=.*$", f"Inherits=MonetCraft-Fallback-{variant},hicolor", index)
                (stage / "index.theme").write_text(index)
                # 同一母版可对应多个入口。只复用本轮取色结果，输出仍是独立文件。
                painted = {}
                missing = {name for group in APP_ICONS.values() for name in group}
                for folder, _, files in source.walk(on_error=raise_walk_error):
                    dest = stage / folder.relative_to(source)
                    dest.mkdir(exist_ok=True)
                    for name in files:
                        if not name.endswith(".svg"):
                            continue
                        missing.discard(name[:-4])
                        original = (folder / name).read_text()
                        if original not in painted:
                            painted[original] = PAINT.sub(recolor, original)
                        (dest / name).write_text(painted[original])
                add_app_icons(bundle, stage, colors, missing)
                stage.rename(target)
        # 先完成整套渲染，再切换链接。清理范围限定为本工具生成的同模式旧缓存。
        for link in (theme, alias):
            if link.is_symlink() and link.readlink() == target:
                continue
            with tempfile.TemporaryDirectory(dir=cache) as tmp:
                staging = Path(tmp) / link.name
                staging.symlink_to(target)
                os.replace(staging, link)
                changed = True
        # Dock 使用实际目录名刷新 Qt 图片缓存，保留每个 SVG 自身的多层颜色。
        manifest = {"theme": target.name, "apps": sorted(
            svg.stem for svg in (target / "scalable/apps").glob("*.svg")
            if re.fullmatch(r"[A-Za-z0-9_.+-]+", svg.stem)
        )}
        dock = cache / "dock.json"
        content = json.dumps(manifest).encode()
        if dock.is_symlink() or not dock.is_file() or dock.read_bytes() != content:
            with tempfile.TemporaryDirectory(dir=cache) as tmp:
                index = Path(tmp) / "dock.json"
                index.write_bytes(content)
                os.replace(index, dock)
            changed = True
        if old and old != target and re.fullmatch(variant + "-[0-9a-f]{64}", old.name):
            if old.is_dir() and not old.is_symlink():
                shutil.rmtree(old)
    return theme.name, changed


def raise_walk_error(error):
    raise error


def sync(colors):
    return sync_with_status(colors)[0]


if __name__ == "__main__":
    print(sync(json.loads(Path(sys.argv[1]).read_text())))
