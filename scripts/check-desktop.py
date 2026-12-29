"""Check Warden's Niri bindings and the evaluated Matugen config from stdin."""
import configparser
import json
import re
import runpy
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import sys
import tomllib
from pathlib import Path

import desktop_keys

ROOT = Path(__file__).resolve().parents[1]


def bindings(path, overrides):
    seen, _, _ = desktop_keys.check(ROOT, path, overrides)
    # CI 还要求主配置和默认外壳的快捷键都实际进入 include 组合。
    for source in (path, desktop_keys.DMS):
        if not any(row.path == source for row in seen):
            sys.exit(f"{source}: 未找到有效快捷键，请检查 include 和 binds 块")
    return seen


def check_fcitx_themes():
    # 直接检查源模板，兼容独立渲染和批量发布两种方式。
    for path in (ROOT / "home/dot/fcitx5/templates").glob("*/theme.conf.template"):
        config = configparser.ConfigParser(interpolation=None)
        config.read_string(path.read_text())
        for area in ("InputPanel", "Menu"):
            for part in ("Background", "Highlight"):
                section = f"{area}/{part}"
                image = path.parent / (config[section]["Image"] + ".template")
                svg = ET.parse(image).getroot()
                margin = config[section + "/Margin"]
                # 九宫格的中心行和列都要有可拉伸像素。
                if (margin.getint("Left") + margin.getint("Right") >= int(svg.attrib["width"]) or
                        margin.getint("Top") + margin.getint("Bottom") >= int(svg.attrib["height"])):
                    sys.exit(f"{image}: {section} 九宫格无可拉伸区域")
                if path.parent.name.startswith("noctalia-inflex"):
                    base = svg[0]
                    width, height = svg.attrib["viewBox"].split()[2:]
                    if (base.tag != "{http://www.w3.org/2000/svg}rect" or
                            base.get("width") != width or base.get("height") != height or
                            base.get("fill") != config[section]["Color"] or
                            any(float(base.get(key, "0")) != 0 for key in ("rx", "ry", "x", "y")) or
                            any(float(base.get(key, "1")) != 1 for key in ("opacity", "fill-opacity"))):
                        sys.exit(f"{image}: Inflex 需要覆盖全图的不透明矩形底色")


def check_templates(templates):
    outputs = {}
    if not templates:
        sys.exit("Matugen 未加载用户模板")
    # 兼容已有的输出路径。用户安装的社区模板单独报告，CI 不读取用户目录。
    external = {"telegram_noctalia", "obs_noctalia", "zathura_noctalia",
                "yazi_noctalia", "zen_browser_content"}
    selected = {}
    for name, template in templates.items():
        output = Path(template["output_path"])
        if output in outputs:
            sys.exit(f"{name} 与 {outputs[output]} 同时写入 {output}")
        outputs[output] = name
        source = Path(template["input_path"])
        if name in external:
            print(f"{name}: 社区模板留给桌面验证")
            continue
        if ".dotfiles" in source.parts:
            source = ROOT.joinpath(*source.parts[source.parts.index(".dotfiles") + 1:])
        if not source.is_file() or not (source.resolve().is_relative_to(ROOT) or
                                        source.resolve().is_relative_to("/nix/store")):
            sys.exit(f"{name}: 模板未随仓库或 Nix 发布 {source}")
        selected[name] = dict(template, input_path=str(source))
    if not selected:
        sys.exit("无可渲染的声明式模板")
    templates = selected

    # 只渲染，绝不运行用户配置的钩子或写入真实配置目录。
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        for mode in ("dark", "light"):
            config = root / "config.toml"
            lines = ["[config]"]
            targets = {}
            for i, (name, template) in enumerate(templates.items()):
                target = root / f"{mode}-{i}"
                # dank16 由 DMS 扩展，独立 Matugen 只用合成色验证模板语法和输出结构。
                source = Path(template["input_path"])
                text = source.read_text()
                if "{{dank16" in text:
                    text = re.sub(r"\{\{dank16(?:term)?\.color([0-9]|1[0-5])\.(?:dark|light|default)\.hex\}\}",
                                  lambda m: f"#{int(m[1]) * 0x101010:06x}", text)
                    source = root / f"input-{i}"
                    source.write_text(text)
                targets[name] = target
                lines.extend([f"[templates.test_{i}]",
                              "input_path = " + json.dumps(str(source)),
                              "output_path = " + json.dumps(str(target))])
            config.write_text("\n".join(lines) + "\n")
            subprocess.run(["matugen", "-c", config, "-m", mode, "color", "hex", "#6750A4"],
                           check=True, cwd=root)
            for name, target in targets.items():
                text = target.read_text()
                if not text.strip() or "{{colors." in text or "<* if" in text:
                    sys.exit(f"{mode} / {name}: 未完成渲染")
                suffix = Path(templates[name]["output_path"]).suffix
                if name == "warden_fcitx5":
                    # 复用发布前校验，覆盖由固定版本的独立主题提供的 SVG。
                    validate = runpy.run_path(str(ROOT / "home/dot/fcitx5/sync-theme.py"))["validate"]
                    themes = json.loads(text)
                    names = {f"fcitx5-dynamic-rounded-{slot}" for slot in ("light", "dark")}
                    names.update(f"noctalia-{kind}{tone}-sync"
                                 for kind in ("mellow", "inflex") for tone in ("", "-dark"))
                    validate(themes, names)
                    for slot in ("light", "dark"):
                        if "selected.svg" not in themes[f"fcitx5-dynamic-rounded-{slot}"]:
                            sys.exit(f"{slot}: 缺少 MD3 Expressive 选中项")
                elif name in ("neovim", "warden_code"):
                    palette = dict(re.findall(r'^\s*(\w+)\s*=\s*"(#[0-9a-fA-F]{6})"', text, re.M))
                    if not palette.get("surface2") or not all(
                        palette.get(key) == palette["surface2"] for key in ("base", "crust")
                    ):
                        sys.exit(f"{mode} / {name}: 编辑区与终端代码底色不一致")
                elif suffix == ".json":
                    json.loads(text)
                elif suffix == ".toml":
                    tomllib.loads(text)
                elif suffix == ".svg":
                    ET.fromstring(text)
    print(f"Matugen 深浅色渲染通过，共 {len(templates)} 个用户模板")


if __name__ == "__main__":
    check_fcitx_themes()
    common = bindings("home/dot/niri/config.kdl", {})
    print(f"Niri + DMS 共 {len(common)} 个快捷键")
    check_templates(tomllib.load(sys.stdin.buffer)["templates"])
