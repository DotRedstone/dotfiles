"""Check Warden's Niri bindings and the evaluated Matugen config from stdin."""
import re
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
    local_count = 0
    for name, template in templates.items():
        output = Path(template["output_path"])
        if output in outputs:
            sys.exit(f"{name} 与 {outputs[output]} 同时写入 {output}")
        outputs[output] = name
        source = Path(template["input_path"])
        if ".dotfiles" in source.parts:
            local_count += 1
            local = ROOT.joinpath(*source.parts[source.parts.index(".dotfiles") + 1:])
            if not local.is_file():
                sys.exit(f"{name}: 找不到模板 {local}")
    if not local_count:
        sys.exit("Matugen 未加载仓库中的用户模板")
    print(f"Matugen 共 {len(outputs)} 个输出，其中 {local_count} 个使用仓库模板")


if __name__ == "__main__":
    common = bindings("home/dot/niri/config.kdl", {})
    for shell in ("dms", "clavis"):
        effective = bindings(f"home/dot/desktop-shells/{shell}-binds.kdl", common)
        print(f"Niri + {shell} 共 {len(effective)} 个快捷键")
    check_templates(tomllib.load(sys.stdin.buffer)["templates"])
