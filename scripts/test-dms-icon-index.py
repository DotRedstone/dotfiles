"""用合成目录核对 DMS 图标索引的刷新边界和扫描顺序。"""

from pathlib import Path
import subprocess
import tempfile

HELPER = Path(__file__).resolve().parents[1] / "home/dot/desktop-shells/warden/icon-index.sh"


def run(action, themes, loose=()):
    return subprocess.check_output(["bash", HELPER, action, str(len(themes)), *themes, *loose], stderr=subprocess.PIPE)


def check(root):
    primary = root / "MonetCraft-Warden"
    fallback = root / "MonetCraft-Fallback-Dark"
    light = root / "light"
    loose = root / "extra icons"
    for folder in (fallback, light, loose):
        folder.mkdir()
    primary.symlink_to(light)
    (light / "demo.svg").touch()
    (fallback / "demo.svg").touch()
    (loose / "legacy.xpm").touch()
    (loose / "nested").mkdir()
    (loose / "nested/ignored.png").touch()
    dirs = [primary, fallback]
    extras = [loose, root / "missing"]

    def key():
        return run("key", dirs, extras)

    before = key()
    assert before and key() == before
    assert run("key", list(reversed(dirs)), extras) != before
    assert run("loose", [], extras).decode().splitlines() == [str(loose / "legacy.xpm")]
    (loose / "legacy.xpm").unlink()
    assert key() != before

    # 可写的同名目录必须继续跟随目录链接，并参与索引失效判断。
    before = key()
    (fallback / "alias").symlink_to(light)
    assert key() != before
    before = key()
    (light / "other.png").touch()
    assert key() != before
    (light / "other.png").unlink()
    assert key() == before
    (light / "demo.svg").write_text("<svg/>")
    assert key() != before
    expected = subprocess.check_output(["find", "-L", *dirs, "(", "-name", "*.svg", "-o", "-name", "*.png", ")"])
    assert run("scan", dirs) == expected

    before = key()
    primary.unlink()
    dark = root / "dark"
    dark.mkdir()
    (dark / "demo.svg").hardlink_to(light / "demo.svg")
    primary.symlink_to(dark)
    assert key() != before
    primary.unlink()
    try:
        key()
    except subprocess.CalledProcessError:
        pass
    else:
        raise AssertionError("目录消失后不能发布有效缓存键")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        check(Path(tmp))
    print("DMS 图标目录检查通过")
