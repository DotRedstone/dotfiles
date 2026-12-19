"""Exercise Home Manager's DMS migration without touching a live desktop."""
import json
import runpy
import tempfile
from pathlib import Path

SHELLS = Path(__file__).resolve().parents[1] / "home/dot/desktop-shells"
migrate = runpy.run_path(str(SHELLS / "migrate-themes.py"))["migrate"]
sync = runpy.run_path(str(SHELLS / "sync-obsidian.py"))["sync"]


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    return path


with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    config = home / ".config"
    gtk = write(config / "gtk-3.0/gtk.css", 'button { padding: 3px; }\n@import url("noctalia.css");\n')
    fcitx = write(config / "fcitx5/conf/classicui.conf", "Theme=noctalia-inflex-sync\nDarkTheme=OriDark\n")
    btop = write(config / "btop/btop.conf", 'color_theme = "noctalia"\nshown_boxes = "cpu"\n')
    yazi = write(config / "yazi/theme.toml", "[flavor]\nlight = 'noctalia'\ndark = 'custom'\n")
    migrate(config)
    assert gtk.read_text() == '@import url("dank-colors.css");\nbutton { padding: 3px; }\n'
    assert (config / "gtk-4.0/gtk.css").read_text() == '@import url("dank-colors.css");\n'
    assert fcitx.read_text() == "Theme=dms-inflex-sync\nDarkTheme=OriDark\n"
    assert btop.read_text() == 'color_theme = "dms"\nshown_boxes = "cpu"\n'
    assert yazi.read_text() == "[flavor]\nlight = 'dms'\ndark = 'custom'\n"
    times = {p: p.stat().st_mtime_ns for p in config.rglob("*") if p.is_file()}
    migrate(config)
    assert all(p.stat().st_mtime_ns == t for p, t in times.items())

    vault = home / "Notes"
    snippets = vault / ".obsidian/snippets"
    snippets.mkdir(parents=True)
    custom = write(snippets / "custom.css", "/* keep */")
    write(config / "obsidian/obsidian.json", json.dumps({"vaults": {
        "active": {"path": str(vault)}, "offline": {"path": str(home / "missing")}
    }}))
    write(home / ".cache/dms/obsidian.css", "/* DMS */")
    sync(home)
    assert (snippets / "dms.css").read_text() == "/* DMS */"
    assert custom.read_text() == "/* keep */" and not (home / "missing").exists()

print("DMS 主题迁移、重复执行和 Obsidian 同步测试通过")
