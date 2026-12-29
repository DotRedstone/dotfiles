"""在部署后核对 Zathura 的实际主题和插件，不打开文档。"""

from pathlib import Path
import re
import subprocess
import tomllib


home = Path.home()
config = home / ".config"
app = config / "zathura"
template = Path(__file__).resolve().parents[1] / "zathurarc.template"
profile = home / ".local/state/home-manager/gcroots/current-home"
entry = (app / "zathurarc").read_text()
assert re.findall(r"^include (.+)$", entry, re.M) == ["warden-theme"]
assert re.search(r'^set recolor-reverse-video\s+"true"$', entry, re.M)
matugen = tomllib.loads((config / "matugen/config.toml").read_text())
rule = matugen["templates"]["zathura_noctalia"]
assert Path(rule["input_path"]).read_bytes() == template.read_bytes()
assert Path(rule["output_path"]) == app / "warden-theme"
theme = (app / "warden-theme").read_text()
settings = dict(re.findall(r'^set (\S+)\s+"([^"]+)"$', theme, re.M))
for key in re.findall(r"^set (\S+)", template.read_text(), re.M):
    # 只有搜索结果的叠加层需要混合，避免覆盖下层文字。
    if key not in ("highlight-color", "highlight-active-color"):
        assert re.fullmatch("#[0-9a-fA-F]{6}", settings[key]), key
assert settings["default-bg"] == settings["index-bg"] == settings["recolor-lightcolor"]
reader = (home / ".nix-profile/bin/zathura").resolve(strict=True)
assert reader.samefile(profile / "home-path/bin/zathura")
plugin = reader.parents[1] / "lib/zathura/libpdf-mupdf.so"
symbols = subprocess.check_output(["nm", "-D", plugin], text=True)
assert " U zathura_recolor_region\n" in symbols
print("实色背景、主题来源和图表插件已核对", settings["default-bg"])
