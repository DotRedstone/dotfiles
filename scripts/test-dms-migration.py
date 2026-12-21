"""Exercise Home Manager's DMS migration without touching a live desktop."""
import runpy
import tempfile
from pathlib import Path

SHELLS = Path(__file__).resolve().parents[1] / "home/dot/desktop-shells"
migrate = runpy.run_path(str(SHELLS / "migrate-themes.py"))["migrate"]


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    return path


with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    config = home / ".config"
    gtk = write(config / "gtk-3.0/gtk.css", 'button { padding: 3px; }\n@import url("dank-colors.css");\n')
    fcitx = write(config / "fcitx5/conf/classicui.conf", "Theme=dms-inflex-sync\nDarkTheme=OriDark\n")
    btop = write(config / "btop/btop.conf", 'color_theme = "dms"\nshown_boxes = "cpu"\n')
    yazi = write(config / "yazi/theme.toml", "[flavor]\nlight = 'dms'\ndark = 'custom'\n")
    migrate(config)
    assert gtk.read_text() == '@import url("noctalia.css");\nbutton { padding: 3px; }\n'
    assert (config / "gtk-4.0/gtk.css").read_text() == '@import url("noctalia.css");\n'
    assert fcitx.read_text() == "Theme=noctalia-inflex-sync\nDarkTheme=OriDark\n"
    assert btop.read_text() == 'color_theme = "noctalia"\nshown_boxes = "cpu"\n'
    assert yazi.read_text() == "[flavor]\nlight = 'noctalia'\ndark = 'custom'\n"
    times = {p: p.stat().st_mtime_ns for p in config.rglob("*") if p.is_file()}
    migrate(config)
    assert all(p.stat().st_mtime_ns == t for p, t in times.items())

print("DMS 主题选择器兼容与重复执行测试通过")
