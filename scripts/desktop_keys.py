"""从 Warden 的 Niri 入口展开快捷键，检查冲突并生成中文 Markdown。"""
import argparse
import ctypes
import html
import json
import re
import sys
from collections import defaultdict
from dataclasses import dataclass
from functools import cache
from pathlib import Path
from urllib.parse import quote

ROOT = Path(__file__).resolve().parents[1]
CONFIG = "home/dot/niri/config.kdl"
SLOT = "home/dot/niri/dms/binds.kdl"
DMS = "home/dot/desktop-shells/dms-binds.kdl"
CLAVIS = "home/dot/desktop-shells/clavis-binds.kdl"
GENERATED = {
    f"home/dot/niri/{name}" for name in (
        "noctalia.kdl", "dms/wpblur.kdl", "dms/windowrules.kdl",
        "dms/cursor.kdl", "warden-surface-colors.kdl",
    )
}


@dataclass(frozen=True)
class Token:
    kind: str
    value: str
    line: int


@dataclass
class Node:
    name: Token
    args: list[Token]
    children: list | None


# 只解析定位节点和读取快捷键所需的 KDL。原始字符串可能包含多行着色器。
LEX = re.compile(
    r'(?P<space>[ \t]+|//[^\n]*|\\[ \t]*(?://[^\n]*)?\n)'
    r'|(?P<block>/\*)|(?P<disable>/-)'
    r'|(?P<raw>r(?P<hash>#*)".*?"(?P=hash))'
    r'|(?P<string>"(?:[^"\\]|\\.)*")'
    r'|(?P<word>[^\s;{}="/\\()]+)|(?P<syntax>[;{}=\n])', re.S)
COMMENT = re.compile(r"/\*|\*/")


def tokens(text, path):
    pos, line = 0, 1
    while pos < len(text):
        m = LEX.match(text, pos)
        if not m:
            raise ValueError(f"{path}:{line}: 无法解析 KDL 字符或字符串")
        end, kind, value = m.end(), m.lastgroup, m[0]
        if kind == "block":
            depth = 1
            for marker in COMMENT.finditer(text, end):
                depth += 1 if marker[0] == "/*" else -1
                if not depth:
                    end = marker.end()
                    break
            else:
                raise ValueError(f"{path}:{line}: 块注释未闭合")
        elif kind != "space":
            if kind == "raw":
                n = len(m["hash"]) + 1
                kind, value = "string", value[n + 1:-n]
            elif kind == "string":
                try:
                    value = json.loads(value)
                    value.encode("utf-8")
                except ValueError:
                    raise ValueError(f"{path}:{line}: 不支持的字符串转义") from None
            elif kind == "syntax":
                kind = value
            yield Token(kind, value, line)
        line += text.count("\n", pos, end)
        pos = end
    yield Token("end", "", line)


def parse(text, path):
    stream = iter(tokens(text, path))
    token = next(stream)

    def take():
        nonlocal token
        old, token = token, next(stream)
        return old

    def nodes(opening=None):
        result = []
        while True:
            while token.kind in (";", "\n"):
                take()
            if token.kind == "end":
                if opening:
                    raise ValueError(f"{path}:{opening.line}: 节点未闭合")
                return result
            if token.kind == "}" and opening:
                take()
                return result
            disabled = token.kind == "disable"
            if disabled:
                take()
                while token.kind == "\n":
                    take()
            if token.kind not in ("string", "word"):
                raise ValueError(f"{path}:{token.line}: 无法解析节点名")
            name, args = take(), []
            while token.kind in ("string", "word", "=", "disable"):
                if token.kind != "disable":
                    args.append(take())
                    continue
                # 行内 /- 只禁用下一个参数或整对属性，不能吞掉后续绑定。
                marker = take()
                if token.kind not in ("string", "word"):
                    raise ValueError(f"{path}:{marker.line}: 无法确定 /- 注释范围")
                take()
                if token.kind == "=":
                    take()
                    if token.kind not in ("string", "word"):
                        raise ValueError(f"{path}:{marker.line}: 被注释的属性缺少值")
                    take()
            children = nodes(take()) if token.kind == "{" else None
            if token.kind not in (";", "\n", "end", "}"):
                raise ValueError(f"{path}:{token.line}: 无法确定节点边界或存在不支持的注释")
            if not disabled:
                result.append(Node(name, args, children))

    return nodes()


def properties(args, location):
    props = {}
    for i in range(0, len(args), 3):
        part = args[i:i+3]
        if (len(part) != 3 or part[1].kind != "=" or part[0].kind == "="
                or part[2].kind == "=" or part[0].value in props):
            raise ValueError(f"{location}: 无法解析属性或属性重复")
        props[part[0].value] = part[2]
    return props


MODIFIERS = {
    "super": "Super", "win": "Super", "ctrl": "Ctrl", "control": "Ctrl",
    "alt": "Alt", "shift": "Shift", "mod3": "Mod3", "iso_level5_shift": "Mod3",
    "mod5": "Mod5", "iso_level3_shift": "Mod5",
}
SPECIAL = {"mouseleft", "mouseright", "mousemiddle", "mouseback", "mouseforward"} | {
    device + "scroll" + direction for device in ("wheel", "touchpad")
    for direction in ("up", "down", "left", "right")
}


@cache
def keysym_lookup():
    # 与 Niri 一样按 XKB 键符比较，避免自行维护 Prior/Page_Up 等别名表。
    try:
        lookup = ctypes.CDLL("libxkbcommon.so.0").xkb_keysym_from_name
    except (OSError, AttributeError):
        raise ValueError("缺少 libxkbcommon.so.0，无法可靠识别 XKB 键名") from None
    lookup.argtypes = [ctypes.c_char_p, ctypes.c_int]
    lookup.restype = ctypes.c_uint32
    return lookup


def normalize(key, mod, location):
    aliases = dict(MODIFIERS, mod=mod)
    parts = key.lower().split("+")
    # 单独轻按修饰键时没有普通键符，末项也参与排序。
    symbol = "" if parts[-1] in aliases else parts.pop()
    if not key or key.endswith("+") or any(part not in aliases for part in parts):
        raise ValueError(f"{location}: 无法识别修饰键或按键组合 {key!r}")
    if symbol and symbol not in SPECIAL:
        # Niri 在普通查找失败后尝试补上 XF86 前缀，例如 AudioMute。
        lookup = keysym_lookup()
        code = 0
        if symbol.isascii() and "\0" not in symbol:
            code = lookup(symbol.encode(), 1) or lookup(("xf86" + symbol).encode(), 1)
        if not code:
            raise ValueError(f"{location}: 无法识别 XKB 键名 {key!r}")
        symbol = code
    return frozenset(aliases[p] for p in parts), symbol


@dataclass
class Binding:
    path: str
    line: int
    key: str
    title: str
    flags: str
    origin: str

    @property
    def location(self):
        return f"{self.path}:{self.line}"


def binding(path, node, origin):
    line = node.name.line
    loc = f"{path}:{line}"
    props = properties(node.args, loc)
    if not node.children or len(node.children) != 1 or node.children[0].children is not None:
        raise ValueError(f"{loc}: 快捷键 {node.name.value!r} 需要一个可识别的动作")
    action = node.children[0]
    command = [action.name.value, *(a.value for a in action.args)]
    title_token = props.get("hotkey-overlay-title")
    title = title_token.value if title_token else ""
    flags = []
    if title_token and title_token.kind != "string":
        if title != "null":
            raise ValueError(f"{loc}: 无法解析 hotkey-overlay-title")
        title = ""
        flags.append("面板隐藏")
    for name, value, label in (("allow-when-locked", "true", "锁屏可用"),
                               ("repeat", "false", "不连发"),
                               ("allow-inhibiting", "false", "应用不可禁用")):
        if name in props and props[name].value == value:
            flags.append(label)
    if not title:
        if (len(command) == 8 and command[:5] == ["spawn", "niri", "msg", "action", "move-column-to-workspace"]
                and command[6:] == ["--focus", "false"]):
            title = f"将列移至工作区 {command[5]}，保持焦点"
        elif command == ["spawn", "niri-power-key"]:
            title = "电源键（锁屏息屏或唤醒屏幕）"
        else:
            title = "动作 " + " ".join(command)
    return Binding(path, line, node.name.value, title, "、".join(flags) or "—", origin)


def collect(root, entry, overrides):
    # switch-binds.sh 把所选模板复制到同一个位置。嵌套 include 相对部署位置解析。
    sources = {SLOT: DMS, **overrides}
    rows, notes, mod_keys = [], [], []
    root = root.resolve()

    def visit(logical, chain, origin, optional=False):
        path = sources.get(logical, logical)
        file = root / path
        if not file.resolve().is_relative_to(root):
            raise ValueError(f"{origin}: include 超出仓库 {logical}")
        if logical in chain:
            raise ValueError(f"{origin}: include 循环 {' → '.join((*chain, logical))}")
        if not file.exists():
            generated = logical in GENERATED
            if optional or generated:
                reason = "生成文件" if generated else "可选文件"
                notes.append(f"{origin} 的{reason} {logical} 缺失，未检查其内容")
                return
            raise ValueError(f"{origin}: 缺少必需文件 {path}")
        if not file.is_file():
            raise ValueError(f"{origin}: 不是普通文件 {path}")
        try:
            text = file.read_text(encoding="utf-8-sig")
        except UnicodeDecodeError:
            raise ValueError(f"{origin}: {path} 不是有效 UTF-8") from None
        for node in parse(text, path):
            loc = f"{path}:{node.name.line}"
            if node.name.value == "binds":
                if node.args or node.children is None:
                    raise ValueError(f"{loc}: 无法解析 binds 块")
                rows.extend(binding(path, child, origin) for child in node.children)
            elif node.name.value == "input":
                for item in node.children or []:
                    if item.name.value == "mod-key":
                        if len(item.args) != 1 or item.args[0].value.lower() not in MODIFIERS or mod_keys:
                            raise ValueError(f"{path}:{item.name.line}: 无法确定唯一 mod-key")
                        mod_keys.append(MODIFIERS[item.args[0].value.lower()])
            elif node.name.value == "include":
                if node.children is not None or not node.args or node.args[0].kind != "string":
                    raise ValueError(f"{loc}: include 需要静态字符串路径")
                name = node.args[0].value
                props = properties(node.args[1:], loc)
                flag = props.get("optional")
                if (not name or Path(name).is_absolute() or any(c in name for c in "~$*?[]\0")
                        or props.keys() - {"optional"}
                        or (flag and (flag.kind != "word" or flag.value not in ("true", "false")))):
                    raise ValueError(f"{loc}: 无法可靠解析 include {name!r}")
                target = ((root / logical).parent / name).resolve()
                if not target.is_relative_to(root):
                    raise ValueError(f"{loc}: include 超出仓库 {name}")
                visit(target.relative_to(root).as_posix(), (*chain, logical), loc,
                      flag is not None and flag.value == "true")

    visit(entry, (), entry)
    if not rows:
        raise ValueError(f"{entry}: 未找到有效快捷键")
    return rows, notes, mod_keys[0] if mod_keys else "Super"


def check(root, entry, overrides):
    groups = defaultdict(list)
    try:
        rows, notes, mod = collect(root, entry, overrides)
        for note in notes:
            print(f"提示：{note}", file=sys.stderr)
        for row in rows:
            groups[normalize(row.key, mod, row.location)].append(row)
    except (OSError, ValueError, RuntimeError) as error:
        print(f"快捷键检查不完整：{error}", file=sys.stderr)
        raise SystemExit(2) from None
    conflicts = [group for group in groups.values() if len(group) > 1]
    for group in conflicts:
        print("快捷键冲突", file=sys.stderr)
        for row in group:
            via = f"（引入于 {row.origin}）" if row.origin != entry else ""
            print(f"  {row.location} {row.key}{via}", file=sys.stderr)
    if conflicts:
        raise SystemExit(1)
    return rows, notes, mod


def cell(value):
    return html.escape(" ".join(value.splitlines())).replace("|", "&#124;").replace("`", "&#96;")


def markdown(rows, notes, mod, layout):
    label = "DMS 默认布局" if layout == "dms" else "Clavis 旧样本（仅供迁移回归）"
    option = "" if layout == "dms" else " --layout clavis"
    lines = [
        f"# Niri 快捷键速查表 · {label}", "",
        f"共 **{len(rows)}** 个声明，`Mod` 对应 `{mod}`。按源码顺序列出，包括快捷键面板隐藏项。",
        "范围限于仓库入口及其启用的 include。本机已有的 DMS 绑定可能保留个人修改。", "",
        "在仓库根目录运行以下命令生成本页，需 Python 3.11+ 和 libxkbcommon。", "",
        "```bash", f"python3 scripts/desktop_keys.py{option} --markdown", "```", "",
        "去掉 `--markdown` 可单独查重。退出码 0 表示已解析范围内无冲突，1 表示冲突，2 表示检查不完整。",
        "用 `--layout clavis` 单独检查旧样本。完整 KDL 语法和实际按键响应需另行验证。", "",
    ]
    sources = defaultdict(list)
    for row in rows:
        sources[row.path].append(row)
    for path, group in sources.items():
        heading = {CONFIG: "Niri 主配置", DMS: "DMS 桌面外壳", CLAVIS: "Clavis 旧样本"}.get(path, cell(path))
        lines += [f"## {heading}（{len(group)}）", "",
                  "| 快捷键 | 功能 | 属性 | 来源 |", "| --- | --- | --- | --- |"]
        for row in group:
            link = f"[{cell(Path(path).name)}:{row.line}](../{quote(path)}#L{row.line})"
            lines.append(f"| `{row.key}` | {cell(row.title)} | {row.flags} | {link} |")
        lines.append("")
    if notes:
        lines += ["## 未展开的 include", "", *(f"- {cell(note)}" for note in notes), ""]
    return "\n".join(lines)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="仓库或临时样本根目录")
    parser.add_argument("--layout", choices=("dms", "clavis"), default="dms",
                        help="选择默认布局或独立的 Clavis 旧样本")
    parser.add_argument("--markdown", action="store_true", help="通过检查后向标准输出写入中文速查表")
    args = parser.parse_args()
    legacy = args.layout == "clavis"
    rows, notes, mod = check(args.root, CONFIG, {SLOT: CLAVIS} if legacy else {})
    if legacy and not any(row.path == CLAVIS for row in rows):
        print("未引用 Clavis 旧样本，请核对 dms/binds.kdl 的 include", file=sys.stderr)
        sys.exit(2)
    if args.markdown:
        sys.stdout.write(markdown(rows, notes, mod, args.layout))
    else:
        label = "Clavis 旧样本" if legacy else "默认布局"
        print(f"Niri {label}共 {len(rows)} 个快捷键，已解析范围内无冲突")
