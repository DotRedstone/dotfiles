"""用合成目录核对 DMS 图标索引的刷新边界和扫描顺序。"""

import json
from pathlib import Path
import subprocess
import sys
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
    (fallback / "dms-index-v1.tsv").write_text("untrusted")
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


def check_build(profile, root):
    """在同一组目录上比较 DMS 原有逐文件评分与预构建索引的所有命中。"""
    service = (profile / "bin/dms").resolve().parents[1] / "share/quickshell/dms/Services"
    js = (service / "IconThemeIndex.js").read_text().removeprefix(".pragma library")
    compare = r"""
const assert = require("node:assert/strict");
const {dirs, lines, files} = JSON.parse(require("node:fs").readFileSync(0, "utf8"));
const expected = create(), actual = create();
for (const file of files)
    add(expected, file, dirs, []);
for (const line of lines) {
    if (line.startsWith("@1\t"))
        addFallback(actual, dirs[1], line.slice(3), dirs, []);
    else
        add(actual, line, dirs, []);
}
assert.equal(actual.fallbacks.length, 1);
for (const name of Object.keys(expected.paths)) {
    assert.equal(lookup(actual, name), expected.paths[name]);
    assert.equal(lookup(actual, name), expected.paths[name]);
}
assert.equal(lookup(actual, "missing-synthetic-icon"), undefined);
"""
    primary = root / "scalable/apps"
    primary.mkdir(parents=True)
    (primary / "cups.svg").touch()
    for mode in ("Dark", "Light"):
        base = profile / "share/icons"
        dirs = [root / "scalable", base / ("MonetCraft-Fallback-" + mode), base / "hicolor"]
        lines = run("scan", dirs).decode().splitlines()
        assert sum(line.startswith("@1\t") for line in lines) == 1
        files = subprocess.check_output(["find", "-L", *dirs, "(", "-name", "*.svg", "-o", "-name", "*.png", ")"],
                                        text=True).splitlines()
        payload = json.dumps(dict(dirs=list(map(str, dirs)), lines=lines, files=files))
        subprocess.run(["node", "-e", js + compare], input=payload, text=True, check=True)
        print(f"{mode} 逐文件与分组索引一致，{len(files)} 个输入，{len(lines)} 行扫描输出")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        check(Path(tmp))
        if len(sys.argv) > 1:
            check_build(Path(sys.argv[1]).absolute() / "home-path", Path(tmp))
    print("DMS 图标目录检查通过")
