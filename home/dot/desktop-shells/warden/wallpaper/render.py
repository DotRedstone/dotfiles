"""由 Warden-Live 静态原稿生成桌面 PNG 和双屏校样。"""
import base64
from pathlib import Path
import subprocess
import xml.etree.ElementTree as ET

HERE = Path(__file__).resolve().parent
SOURCE = HERE.parents[4] / "modules/system/desktop/warden-live/assets"
ET.register_namespace("", "http://www.w3.org/2000/svg")
SCENES = ("Dawn", "Noon", "Sunset", "Night")


def desktop(name):
    svg = ET.parse(SOURCE / f"{name}.svg").getroot()
    # 山脊之前依次是天色、星点和日月。保留山湖轮廓，压低时钟下方的亮点。
    for item in svg:
        if item.get("d", "").startswith("M-100 592"):
            break
        if item.get("r") == "86" or item.get("mask") == "url(#luna)":
            if name == "Noon":
                item.set("cx", "1225")
                item.set("cy", "225")
            continue
        if item.get("cx") or item.tag.endswith("}g"):
            item.set("opacity", "0.38")
    else:
        raise ValueError(f"{name} 原稿的山脊结构已变更")

    # 以天空和近岸原色收束上下边缘，中段保留原有分色。
    shore = next(item.get("fill") for item in svg if item.get("d", "").startswith("M-150 634"))
    for key, color, start, end in (
        ("bar", svg[0].get("fill"), "0%", "20%"),
        ("dock", shore, "100%", "84%"),
    ):
        svg.append(ET.fromstring(f"""
          <defs><linearGradient id="{key}" x1="0" x2="0" y1="{start}" y2="{end}">
            <stop stop-color="{color}" stop-opacity=".74"/>
            <stop offset="1" stop-color="{color}" stop-opacity="0"/>
          </linearGradient></defs>"""))
        svg.append(ET.fromstring(f'<rect x="-100" width="1800" height="1000" fill="url(#{key})"/>'))
    return ET.tostring(svg)


def raster(data, width):
    return subprocess.check_output(["rsvg-convert", "-w", str(width)], input=data)


def main():
    sheet = ['''<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
        width="1320" height="1736" font-family="sans-serif" fill="#ede7f2">
        <rect width="100%" height="100%" fill="#19181f"/>
        <text x="32" y="45" font-size="26">Warden-Live   /   山湖</text>
        <text x="32" y="80">16:10    ·    1755 × 1097   @ 1.75×</text>
        <text x="650" y="80">16:9    ·    2560 × 1440   @ 1×</text>''']
    for i, (name, hour) in enumerate(zip(SCENES, ("05", "08", "17", "20"))):
        scene = desktop(name)
        (HERE / f"{name}.png").write_bytes(raster(scene, 3840))
        thumb = base64.b64encode(raster(scene, 1280)).decode()
        y = 119 + 402 * i
        sheet.append(f'<text x="32" y="{y}" font-size="19">{hour}:00    {name}</text>')
        for x, w in ((32, 576), (650, 640)):
            sheet.append(f'''<image x="{x}" y="{y+10}" width="{w}" height="360"
                preserveAspectRatio="xMidYMid slice" xlink:href="data:image/png;base64,{thumb}"/>''')
    sheet.append("</svg>")
    (HERE / "comparison.png").write_bytes(raster("".join(sheet).encode(), 1320))


if __name__ == "__main__":
    main()
