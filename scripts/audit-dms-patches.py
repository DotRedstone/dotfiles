"""按 dms-package.nix 的接入顺序只读审计 Go 和 UI 补丁，不执行 Nix 或 patch。"""

import argparse
import re
import sys
from collections import defaultdict
from pathlib import Path

PACKAGE = Path(__file__).resolve().parents[1] / "home/dot/desktop-shells/dms-package.nix"
CALL = re.compile(r"(apply_ui_patch|patch\s+[^<]*<)\s*\$\{\./([\w.+-][\w./+-]*\.patch)\}")
HEADER = re.compile(
    r"^--- (a/[^\t\n]+|/dev/null)(?:\t.*)?\n"
    r"\+\+\+ (b/[^\t\n]+|/dev/null)(?:\t.*)?\n@@ ", re.MULTILINE
)
# DMS 9f39bde 中交换顺序会导致零模糊应用失败的直接前置项。
# 升级或重制补丁时重新交换验证；同文件的独立改动无需锁定顺序。
UI_REQUIRES = {
    "warden/tray.patch": "warden/notifications.patch",
    "warden/notification-icons.patch": "warden/tray.patch",
    "warden/popup-performance.patch": "warden/notifications.patch",
    "warden/common.patch": "warden/launcher.patch",
    "warden/controls/tile.patch": "warden/shell.patch",
    "warden/surfaces.patch": "warden/shell.patch",
}


def targets(text):
    # -p1 去掉 a/、b/。新建与删除只有一侧有路径，同一补丁内按文件去重。
    return {path[2:] for pair in HEADER.findall(text) for path in pair if path != "/dev/null"}


def audit(package, read_patch):
    print("仅静态审计补丁引用、已知前置项与文件头，未验证补丁能否应用、构建或运行。")
    touched = defaultdict(list)
    errors = []
    seen = {}
    conditions = {"enableLake": "可选壁纸", "enableSearch": "可选检索"}
    optional = None
    count = 0
    for number, raw in enumerate(package.splitlines(), 1):
        line = raw.partition("#")[0].strip()
        if condition := re.fullmatch(r"\$\{lib\.optionalString\s+(\w+)\s+''", line):
            optional = condition[1]
            continue
        if line == "''}":
            optional = None
            continue
        if line.startswith("apply_ui_patch()") or (line.startswith("patch ") and line.endswith('< "$1"')):
            continue
        if not re.match(r"(?:apply_ui_patch|patch)\b", line):
            continue
        match = CALL.fullmatch(line)
        if not match or ".." in Path(match[2]).parts:
            errors.append(f"第 {number} 行无法识别补丁调用或路径")
            continue
        layer = "UI" if match[1] == "apply_ui_patch" else "Go"
        name = match[2]
        count += 1
        label = f"{count:02} {layer} {name}"
        if optional:
            label += f" [{conditions.get(optional, '可选')} {optional}]"
        if (layer, name) in seen:
            errors.append(f"第 {number} 行重复接入 {name}")
            print(f"{label}  重复接入")
            continue
        seen[layer, name] = optional
        if layer == "UI" and name in UI_REQUIRES:
            required = UI_REQUIRES[name]
            if (layer, required) not in seen or seen[layer, required] not in (None, optional):
                errors.append(f"第 {number} 行 {name} 需要在同一启用条件下先接入 {required}")
        try:
            files = targets(read_patch(name))
        except (OSError, UnicodeError) as exc:
            errors.append(f"{name} 缺失或无法读取（{exc}）")
            print(f"{label}  读取失败")
            continue
        if not files:
            errors.append(f"{name} 无有效统一差异文件头")
        print(f"{label}  {len(files)} 个目标")
        for path in files:
            touched[layer, path].append(name)

    if optional:
        errors.append(f"{optional} 可选块未闭合")
    if not count:
        errors.append("未找到补丁调用")
    shared = {key: names for key, names in touched.items() if len(names) > 1}
    print(f"共 {count} 次接入，{len(touched)} 个目标，{len(shared)} 个跨补丁目标（不代表冲突）")
    for (layer, path), names in sorted(shared.items()):
        print(f"{layer} {path}  {' → '.join(names)}")
    for error in errors:
        print(f"错误：{error}", file=sys.stderr)
    return int(bool(errors))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("package", nargs="?", type=Path, default=PACKAGE, help="默认使用仓库内的 dms-package.nix")
    package = parser.parse_args().package

    def read_patch(name):
        path = package.parent / name
        if not path.resolve().is_relative_to(package.parent.resolve()):
            raise OSError("补丁路径超出打包目录")
        return path.read_text(encoding="utf-8")

    try:
        return audit(package.read_text(encoding="utf-8"), read_patch)
    except (OSError, UnicodeError) as exc:
        print(f"无法读取打包定义：{exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
