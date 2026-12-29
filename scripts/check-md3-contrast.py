"""离线检查 DMS 色板中浅色和深色的 MD3E 语义配对。"""

import argparse
import json
import re
import sys
from pathlib import Path

SURFACES = (
    "surface", "surface_dim", "surface_bright",
    "surface_container_lowest", "surface_container_low", "surface_container",
    "surface_container_high", "surface_container_highest",
)
# 前景、背景、最低对比度。轮廓按控件边界检查，其余配对按普通文字检查。
PAIRS = [
    *((fg, bg, 4.5) for fg in ("on_surface", "on_surface_variant") for bg in SURFACES),
    ("on_surface_variant", "surface_variant", 4.5),
    ("inverse_on_surface", "inverse_surface", 4.5),
    *((f"on_{bg}", bg, 4.5) for role in ("primary", "secondary", "tertiary", "error")
      for bg in (role, f"{role}_container")),
    ("primary", "surface", 4.5),
    ("error", "surface", 4.5),
    ("outline", "surface", 3.0),
]
ROLES = sorted({role for fg, bg, _ in PAIRS for role in (fg, bg)})


def linear(channel):
    value = channel / 255
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def luminance(color):
    red, green, blue = map(linear, bytes.fromhex(color[1:]))
    return 0.2126 * red + 0.7152 * green + 0.0722 * blue


def check_pair(mode, levels, fg, bg, minimum):
    ratio = None
    status = "skipped"
    if fg in levels and bg in levels:
        low, high = sorted((levels[fg], levels[bg]))
        ratio = (high + 0.05) / (low + 0.05)
        status = "pass" if ratio >= minimum else "fail"
    return {
        "mode": mode, "foreground": fg, "background": bg,
        "ratio": ratio, "minimum": minimum, "status": status,
    }


def check_palette(data):
    if not isinstance(data, dict):
        return [], [{"path": "$", "code": "expected_object"}]
    colors = data.get("colors")
    if not isinstance(colors, dict):
        code = "missing" if "colors" not in data else "expected_object"
        return [], [{"path": "colors", "code": code}]

    checks = []
    errors = []
    for mode in ("light", "dark"):
        branch = colors.get(mode)
        path = f"colors.{mode}"
        if not isinstance(branch, dict):
            code = "missing" if mode not in colors else "expected_object"
            errors.append({"path": path, "code": code})
            continue

        # 按角色报告一次错误，避免共享底色缺失时重复报错或用另一分支补色。
        levels = {}
        for role in ROLES:
            value = branch.get(role)
            if isinstance(value, str) and re.fullmatch(r"#[0-9a-fA-F]{6}", value):
                levels[role] = luminance(value)
            else:
                code = "missing" if role not in branch else "invalid_color"
                errors.append({"path": f"{path}.{role}", "code": code})
        checks.extend(check_pair(mode, levels, *pair) for pair in PAIRS)
    return checks, errors


def report(checks, errors, as_json):
    counts = {s: sum(row["status"] == s for row in checks) for s in ("pass", "fail", "skipped")}
    code = 2 if errors else 1 if counts["fail"] else 0
    if as_json:
        print(json.dumps({"exit_code": code, "summary": counts, "checks": checks, "errors": errors}))
    else:
        for error in errors:
            print(f"ERROR {error['path']} {error['code']}", file=sys.stderr)
        for row in checks:
            ratio = "-" if row["ratio"] is None else f"{row['ratio']:.6f}"
            print(f"{row['status'].upper():7} {row['mode']} "
                  f"{row['foreground']} / {row['background']}  {ratio}  最低 {row['minimum']}")
        print(f"通过 {counts['pass']}，不足 {counts['fail']}，跳过 {counts['skipped']}，错误 {len(errors)}")
    return code


def reject_constant(value):
    # json.loads 默认允许 NaN 和 Infinity。
    raise ValueError(value)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("palette", help="DMS 色板 JSON 文件，- 表示标准输入")
    parser.add_argument("--json", action="store_true", help="输出 JSON 报告")
    args = parser.parse_args()
    try:
        raw = sys.stdin.buffer.read() if args.palette == "-" else Path(args.palette).read_bytes()
        data = json.loads(raw.decode("utf-8"), parse_constant=reject_constant)
    except OSError:
        return report([], [{"path": "$", "code": "read_error"}], args.json)
    except (ValueError, RecursionError):
        return report([], [{"path": "$", "code": "invalid_json"}], args.json)
    return report(*check_palette(data), args.json)


if __name__ == "__main__":
    sys.exit(main())
