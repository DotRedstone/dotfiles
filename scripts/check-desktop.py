"""Check Warden's Niri bindings and the evaluated Matugen config from stdin."""
import json
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def bindings(path, inherited):
    # 仅检查仓库中 binds 块的快捷键声明，完整语法由 Niri 处理。
    seen = inherited.copy()
    inside = False
    for line_no, line in enumerate((ROOT / path).read_text().splitlines(), 1):
        if line.strip() == "binds {":
            inside = True
        elif line == "}":
            inside = False
        elif inside and (match := re.match(r"\s*([\w+_-]+)\s+[^{}]*\{", line)):
            key = match[1]
            *mods, symbol = key.lower().split("+")
            normalized = (frozenset("mod" if m == "super" else m for m in mods), symbol)
            location = f"{path}:{line_no}"
            if normalized in seen:
                sys.exit(f"{location}: {key} 与 {seen[normalized]} 重复")
            seen[normalized] = location
    if seen == inherited:
        sys.exit(f"{path}: 未找到快捷键，请检查 binds 块或更新解析规则")
    return seen


def check_templates(templates):
    outputs = {}
    if not templates:
        sys.exit("Matugen 未加载用户模板")
    for name, template in templates.items():
        output = Path(template["output_path"])
        if output in outputs:
            sys.exit(f"{name} 与 {outputs[output]} 同时写入 {output}")
        outputs[output] = name
        source = Path(template["input_path"])
        if not source.is_file() or source.parent.name != "store":
            sys.exit(f"{name}: 输入必须是随 Nix 发布的模板 {source}")
        if "noctalia" in str(template).lower():
            sys.exit(f"{name}: 仍依赖旧外壳")

    # 只渲染，绝不运行用户配置的钩子或写入真实配置目录。
    with tempfile.TemporaryDirectory() as temp:
        root = Path(temp)
        for mode in ("dark", "light"):
            config = root / "config.toml"
            lines = ["[config]"]
            targets = {}
            for i, (name, template) in enumerate(templates.items()):
                target = root / f"{mode}-{i}"
                targets[name] = target
                lines.extend([f"[templates.test_{i}]",
                              "input_path = " + json.dumps(template["input_path"]),
                              "output_path = " + json.dumps(str(target))])
            config.write_text("\n".join(lines) + "\n")
            subprocess.run(["matugen", "-c", config, "-m", mode, "color", "hex", "#6750A4"],
                           check=True, cwd=root)
            for name, target in targets.items():
                text = target.read_text()
                if not text.strip() or "{{colors." in text or "<* if" in text:
                    sys.exit(f"{mode} / {name}: 未完成渲染")
                suffix = Path(templates[name]["output_path"]).suffix
                if suffix == ".json":
                    json.loads(text)
                elif suffix == ".toml":
                    tomllib.loads(text)
                elif suffix == ".svg":
                    ET.fromstring(text)
    print(f"Matugen 深浅色渲染通过，共 {len(outputs)} 个用户模板")


if __name__ == "__main__":
    common = bindings("home/dot/niri/config.kdl", {})
    for shell in ("dms", "clavis"):
        effective = bindings(f"home/dot/desktop-shells/{shell}-binds.kdl", common)
        print(f"Niri + {shell} 共 {len(effective)} 个快捷键")
    check_templates(tomllib.load(sys.stdin.buffer)["templates"])
