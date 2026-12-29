"""在临时 HOME 中验证已构建的 kdeglobals-injector，不连接用户会话。"""

from configparser import RawConfigParser
import json
from pathlib import Path
import subprocess
import sys
import tempfile


def check(home, injector):
    share = home / ".local/share"
    bundle = share / "warden-monetcraft/current"
    dock = bundle.parent / "rendered/dock.json"
    alias = share / "icons/MonetCraft-Warden"
    target = home / ".config/kdeglobals"
    scheme = share / "color-schemes/noctalia.colors"
    palette = home / ".cache/dolphin-noctalia-theme/colors.json"
    palette.parent.mkdir(parents=True)
    target.parent.mkdir()
    target.write_text("[KFileDialog Settings]\nPlaces Icons Static Size=30\n")
    colors = dict.fromkeys(("surface", "surface_variant", "on_surface", "on_surface_variant",
                            "primary", "primary_container"), "#123456")

    def apply(mode):
        palette.write_text(json.dumps(dict(colors, mode=mode)))
        subprocess.run([injector], env={"HOME": str(home), "LANG": "C.UTF-8"}, check=True)
        config = RawConfigParser(delimiters=("=",))
        config.optionxform = str
        config.read(target)
        assert config["KFileDialog Settings"]["Places Icons Static Size"] == "30"
        general = config["General"]
        for key, size in (("font", 11), ("smallestReadableFont", 9), ("toolBarFont", 10), ("menuFont", 10)):
            assert general[key].startswith(f"Inter,{size},"), (key, general[key])
        assert general["fixed"].startswith("Maple Mono NF,11,")

    apply("dark")
    assert "Theme=Papirus-Dark" in target.read_text()
    svg = '<svg><path fill="#000000" data-mc-fill="primary" stroke="#777777"/></svg>'
    for mode in ("Light", "Dark"):
        theme = bundle / ("MonetCraft-" + mode)
        apps = theme / "scalable/apps"
        apps.mkdir(parents=True)
        (theme / "index.theme").write_text("[Icon Theme]\nInherits=hicolor\n")
        for name in ("example", "alias"):
            (apps / (name + ".svg")).write_text(svg)

    apply("dark")
    dark = alias.resolve()
    apps = dark / "scalable/apps"
    assert (apps / "example.svg").read_text() == svg.replace("#000000", "#123456")
    assert not (apps / "example.svg").samefile(apps / "alias.svg")
    assert json.loads(dock.read_text()) == {"theme": dark.name, "apps": ["alias", "example"]}

    def stamps():
        paths = (alias, alias.with_name(alias.name + "-Dark"), dock, target, scheme)
        return [(f.lstat().st_ino, f.lstat().st_mtime_ns) for f in paths]

    before = stamps()
    apply("dark")
    assert before == stamps()
    dock.write_text("invalid")
    apply("dark")
    assert json.loads(dock.read_text())["theme"] == dark.name
    apply("light")
    assert alias.resolve().name.startswith("Light-")
    apply("dark")
    assert alias.resolve() == dark
    colors["primary"] = "#abcdef"
    apply("dark")
    assert alias.resolve() != dark and not dark.exists()
    assert "#abcdef" in (alias / "scalable/apps/example.svg").read_text()


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        check(Path(tmp), Path(sys.argv[1]).absolute())
    print("图标回退、独立文件、重复取色、索引修复和明暗切换通过")
