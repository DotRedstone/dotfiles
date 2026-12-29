"""按 dms-package.nix 的接入顺序只读审计 Go 和 UI 补丁，可在临时副本离线重放。"""

import argparse
import itertools
import os
import re
import shutil
import subprocess
import sys
import tempfile
from collections import defaultdict
from pathlib import Path
from typing import NamedTuple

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

# 独立开关不能互换，否则默认配置也可能加载检索或壁纸补丁。
UI_GATES = {
    "warden/wallpaper/guard.patch": "enableLake",
    "warden/search/file-actions.patch": "enableSearch",
}


class Patch(NamedTuple):
    line: int
    name: str
    condition: str | None
    files: set[str]
    text: str


def targets(text):
    # -p1 去掉 a/、b/。新建与删除只有一侧有路径，同一补丁内按文件去重。
    return {path[2:] for pair in HEADER.findall(text) for path in pair if path != "/dev/null"}


def replay(base, patches, label):
    # 按文件头只复制可能修改的普通文件，不用硬链接。新建文件和已删除文件交给 patch 判断。
    with tempfile.TemporaryDirectory(prefix="dms-audit-") as tmp:
        for name in sorted(set().union(*(p.files for p in patches))):
            src = base / name
            if not src.resolve().is_relative_to(base):
                raise OSError(f"目标路径超出基础目录：{name}")
            dest = Path(tmp) / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            if src.is_file():
                shutil.copyfile(src, dest)
        for patch in patches:
            result = subprocess.run(
                ["patch", "--unified", "--batch", "--forward", "--fuzz=0",
                 "--no-backup-if-mismatch", "--reject-file=-", "-g0", "-p1"],
                cwd=tmp, input=patch.text, encoding="utf-8", stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT, env={"PATH": os.environ["PATH"], "LC_ALL": "C"}, check=False,
            )
            location = f"第 {patch.line} 行 {patch.name}"
            if result.returncode:
                raise ValueError(f"{location} 失败\n{result.stdout.rstrip()}")
            if "(offset " in result.stdout:
                print(f"提示：{label} {location} 存在行偏移\n{result.stdout.rstrip()}", file=sys.stderr)


def check_combinations(layer, base, patches):
    if not patches or not base.is_dir():
        print(f"错误：{layer} 未找到补丁或基础目录 {base}", file=sys.stderr)
        return 1
    switches = sorted({p.condition for p in patches if p.condition})
    failed = False
    for values in itertools.product((0, 1), repeat=len(switches)):
        flags = dict(zip(switches, values, strict=True))
        label = " ".join([layer, *(f"{k}={v}" for k, v in flags.items())])
        active = [p for p in patches if not p.condition or flags[p.condition]]
        try:
            replay(base.resolve(), active, label)
        except (OSError, ValueError) as exc:
            failed = True
            print(f"错误：{label} {exc}", file=sys.stderr)
        else:
            print(f"{label} 顺向零模糊重放通过，{len(active)} 份补丁")
    return int(failed)


def audit(package, read_patch, bases=None):
    if bases:
        print("仅在临时副本重放指定层的补丁，未执行 Nix、复制替换步骤、构建或运行。")
    else:
        print("仅静态审计补丁引用、已知前置项与文件头，未验证补丁能否应用、构建或运行。")
    plans = defaultdict(list)
    touched = defaultdict(list)
    errors = []
    seen = {}
    conditions = {"enableLake": "可选壁纸", "enableSearch": "可选检索"}
    declared = set()
    optional = None
    count = 0
    for number, raw in enumerate(package.splitlines(), 1):
        line = raw.partition("#")[0].strip()
        declared.update(re.findall(r"\b(\w+)\s*\?", line))
        if condition := re.fullmatch(r"\$\{lib\.optionalString\s+(\w+)\s+''", line):
            if optional or condition[1] not in conditions:
                errors.append(f"第 {number} 行不支持嵌套或未知可选块 {condition[1]}")
            optional = condition[1]
            continue
        if line == "''}":
            if not optional:
                errors.append(f"第 {number} 行可选块未开启")
            optional = None
            continue
        if "lib.optionalString" in line:
            errors.append(f"第 {number} 行不支持该可选条件写法")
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
        if layer == "UI" and name in UI_GATES and optional != UI_GATES[name]:
            errors.append(f"第 {number} 行 {name} 需要 {UI_GATES[name]} 条件")
        if layer == "UI" and name in UI_REQUIRES:
            required = UI_REQUIRES[name]
            if (layer, required) not in seen or seen[layer, required] not in (None, optional):
                errors.append(f"第 {number} 行 {name} 需要在同一启用条件下先接入 {required}")
        try:
            text = read_patch(name)
            files = targets(text)
        except (OSError, UnicodeError) as exc:
            errors.append(f"{name} 缺失或无法读取（{exc}）")
            print(f"{label}  读取失败")
            continue
        if not files:
            errors.append(f"{name} 无有效统一差异文件头")
        if any(Path(p).is_absolute() or ".." in Path(p).parts for p in files):
            errors.append(f"{name} 含越界目标路径")
        plans[layer].append(Patch(number, name, optional, files, text))
        print(f"{label}  {len(files)} 个目标")
        for path in files:
            touched[layer, path].append(name)

    if optional:
        errors.append(f"{optional} 可选块未闭合")
    for name, flag in UI_GATES.items():
        if flag in declared and ("UI", name) not in seen:
            errors.append(f"{flag} 缺少 {name}")
    if not count:
        errors.append("未找到补丁调用")
    shared = {key: names for key, names in touched.items() if len(names) > 1}
    print(f"共 {count} 次接入，{len(touched)} 个目标，{len(shared)} 个跨补丁目标（不代表冲突）")
    for (layer, path), names in sorted(shared.items()):
        print(f"{layer} {path}  {' → '.join(names)}")
    for error in errors:
        print(f"错误：{error}", file=sys.stderr)
    if errors:
        return 1
    failed = 0
    for layer, base in (bases or {}).items():
        failed |= check_combinations(layer, base, plans[layer])
    return failed


def main():
    parser = argparse.ArgumentParser(
        description=__doc__,
        epilog="默认仅静态审计。提供基础目录后，使用 GNU patch 分别重放该层所有开关组合。"
               "每组遇到首个失败即停止，修复后请重跑。不会执行打包脚本或验证运行时行为。",
    )
    parser.add_argument("package", nargs="?", type=Path, default=PACKAGE, help="默认使用仓库内的 dms-package.nix")
    parser.add_argument("--ui-base", type=Path, help="未打 UI 补丁、已合并 DCommon 的 dms 目录")
    parser.add_argument("--core-base", type=Path, help="未打 Go 补丁的 core 目录")
    args = parser.parse_args()
    package = args.package
    bases = {k: v for k, v in (("Go", args.core_base), ("UI", args.ui_base)) if v}

    def read_patch(name):
        path = package.parent / name
        if not path.resolve().is_relative_to(package.parent.resolve()):
            raise OSError("补丁路径超出打包目录")
        return path.read_text(encoding="utf-8")

    try:
        return audit(package.read_text(encoding="utf-8"), read_patch, bases)
    except (OSError, UnicodeError) as exc:
        print(f"无法读取打包定义：{exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
