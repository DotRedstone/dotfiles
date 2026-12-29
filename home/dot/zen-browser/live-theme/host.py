"""只向 Zen 发送固定的主题字段，不接受扩展提供的文件名或命令。"""
import json
import os
from pathlib import Path
import re
import select
import struct
import sys


def palette(data):
    mode = data["mode"]
    if mode not in ("light", "dark"):
        raise ValueError("unknown mode")
    colors = data["colors"][mode]
    dark = mode == "dark"
    surface = colors["surface_container" if dark else "surface_container_low"]
    field = colors["surface_container_highest" if dark else "surface_container_high"]
    result = {
        "frame": surface, "tab_background_text": colors["on_surface"],
        "toolbar": surface, "toolbar_text": colors["on_surface"],
        "toolbar_field": field, "toolbar_field_text": colors["on_surface"],
        "toolbar_field_border": colors["on_surface_variant"],
        "tab_line": colors["primary"], "tab_selected": colors["secondary_container"],
        "tab_text": colors["on_secondary_container"],
        "popup": field, "popup_text": colors["on_surface"],
        "popup_highlight": colors["secondary_container"],
        "popup_highlight_text": colors["on_secondary_container"],
    }
    page = colors.get("surface", colors.get("background", surface))
    if not all(re.fullmatch(r"#[0-9a-fA-F]{6}", v) for v in [page, *result.values()]):
        raise ValueError("invalid color")
    return {"surface": page, "colors": result, "properties": {"color_scheme": mode}}


def main():
    cache = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    path = cache / "dms/dms-colors.json"
    stamp = previous = None
    while True:
        try:
            stat = path.stat()
            current = stat.st_ino, stat.st_mtime_ns, stat.st_size
            if current != stamp and 0 < stat.st_size <= 1024 * 1024:
                theme = palette(json.loads(path.read_bytes()))
                if theme != previous:
                    payload = json.dumps(theme).encode()
                    sys.stdout.buffer.write(struct.pack("=I", len(payload)) + payload)
                    sys.stdout.buffer.flush()
                    previous = theme
                stamp = current
        except BrokenPipeError:
            return
        except (OSError, ValueError, KeyError, TypeError):
            pass  # 原子替换或写入未完成时保留上一套配色。
        # 浏览器断开端口时 stdin 关闭，立即结束。闲时只检查文件元数据。
        if select.select([sys.stdin], [], [], 2)[0]:
            return


if __name__ == "__main__":
    main()
