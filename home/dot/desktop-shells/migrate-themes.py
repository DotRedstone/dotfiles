"""仅将旧版 DMS 的已知选择器迁回本机兼容路径，保留自定义值。"""
import os
import re
import sys
import tempfile
from pathlib import Path


def update(path, transform):
    if path.is_symlink() or (path.exists() and not path.is_file()):
        print(f"DMS: 跳过非普通文件 {path}", file=sys.stderr)
        return
    old = path.read_text() if path.exists() else ""
    new = transform(old)
    if old == new:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False)
    try:
        with tmp:
            tmp.write(new)
        if path.exists():
            os.chmod(tmp.name, path.stat().st_mode & 0o777)
        os.replace(tmp.name, path)
    finally:
        Path(tmp.name).unlink(missing_ok=True)


def gtk(css):
    css = re.sub(r"""(?m)^[ \t]*@import\s+url\(["'](?:dank-colors|dms)\.css["']\);[ \t]*\n?""", "", css)
    if re.search(r"""(?m)^[ \t]*@import\s+(?:url\()?["']noctalia\.css["']""", css):
        return css
    return '@import url("noctalia.css");\n' + css


def migrate(config):
    for version in ("3.0", "4.0"):
        update(config / f"gtk-{version}/gtk.css", gtk)
    update(config / "fcitx5/conf/classicui.conf", lambda text: re.sub(
        r"(?m)^(Theme|DarkTheme)=dms-((?:mellow|inflex)(?:-dark)?(?:-sync)?)$",
        r"\1=noctalia-\2", text))
    update(config / "btop/btop.conf", lambda text: re.sub(
        r'(?m)^(color_theme\s*=\s*")dms(")', r"\1noctalia\2", text or 'color_theme = "noctalia"\n'))
    update(config / "yazi/theme.toml", lambda text: re.sub(
        r"""(?m)^(\s*(?:light|dark|use)\s*=\s*["'])dms(["'])""", r"\1noctalia\2",
        text or '[flavor]\ndark = "noctalia"\nlight = "noctalia"\n'))


if __name__ == "__main__":
    migrate(Path.home() / ".config")
