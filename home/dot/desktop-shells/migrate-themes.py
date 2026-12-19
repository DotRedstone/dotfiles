"""Keep app-owned config writable. Only migrate known selectors and GTK imports."""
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
    css = re.sub(r"""(?m)^[ \t]*@import\s+url\(["']noctalia\.css["']\);[ \t]*\n?""", "", css)
    if re.search(r"""(?m)^[ \t]*@import\s+(?:url\()?["']dank-colors\.css["']""", css):
        return css
    return '@import url("dank-colors.css");\n' + css


def migrate(config):
    for version in ("3.0", "4.0"):
        update(config / f"gtk-{version}/gtk.css", gtk)
    update(config / "fcitx5/conf/classicui.conf", lambda text: re.sub(
        r"(?m)^(Theme|DarkTheme)=noctalia-((?:mellow|inflex)(?:-dark)?(?:-sync)?)$",
        r"\1=dms-\2", text))
    update(config / "btop/btop.conf", lambda text: re.sub(
        r'(?m)^(color_theme\s*=\s*")noctalia(")', r"\1dms\2", text or 'color_theme = "dms"\n'))
    update(config / "yazi/theme.toml", lambda text: re.sub(
        r"""(?m)^(\s*(?:light|dark|use)\s*=\s*["'])noctalia(["'])""", r"\1dms\2",
        text or '[flavor]\ndark = "dms"\nlight = "dms"\n'))


if __name__ == "__main__":
    migrate(Path.home() / ".config")
