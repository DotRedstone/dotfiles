"""从 systemd-boot 的已安装条目生成 Warden 图形菜单。"""
import datetime as dt
from pathlib import Path
import os
import re
import struct
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

SVG = "{http://www.w3.org/2000/svg}"
ET.register_namespace("", SVG[1:-1])
PHASES = ("Dawn", "Noon", "Sunset", "Night")


def entries(esp):
    loader = esp / "loader"
    default = re.search(r"^default\s+(\S+)", (loader / "loader.conf").read_text(), re.M)
    rows = []
    for path in (loader / "entries").glob("nixos-*.conf"):
        if not re.fullmatch(r"nixos-[a-f0-9]{64}\.conf", path.name):
            continue
        data = path.read_text()
        version = re.search(r"^version[ \t]+([0-9]+)$", data, re.M)
        if not version:
            continue
        number = int(version[1])
        try:
            timestamp = Path(f"/nix/var/nix/profiles/system-{number}-link").lstat().st_mtime
            stamp = dt.datetime.fromtimestamp(timestamp, dt.timezone(dt.timedelta(hours=8)))
            date, time = stamp.strftime("%m/%d"), stamp.strftime("%H:%M")
        except FileNotFoundError:
            built = re.search(r"built on \d{4}-(\d\d)-(\d\d)", data)
            date, time = ("/".join(built.groups()) if built else ""), ""
        info = re.search(r"^title .*?NixOS .*?(\d\d\.\d\d)\..*?Linux ([0-9.]+)", data, re.M)
        rows.append((number, path.name, date, time, info.groups() if info else ("", "")))
    rows.sort(reverse=True)
    if not default or not 1 <= len(rows) <= 5:
        raise ValueError("缺少默认条目或世代数量超出菜单布局")
    return rows, [row[1] for row in rows].index(default[1])


def frame(phase, rows, selected):
    root = ET.parse(Path(__file__).parent / "art" / f"{phase}.svg").getroot()

    def label(parent, x, y, size, value, color, **attrs):
        elem = ET.SubElement(parent, SVG + "text", x=str(x), y=str(y), fill=color)
        elem.attrib.update({"font-family": "DejaVu Sans", "font-size": str(size), **attrs})
        elem.text = str(value)

    ET.SubElement(root, SVG + "rect", x="0", y="1000", width="1600", height="520", fill=root[0].get("fill"))
    ink = root.get("data-on-normal")
    label(root, 58, 938, 21, "Esc   systemd-boot", ink)
    label(root, 1540, 938, 21, "UEFI", ink, **{"text-anchor": "end"})
    release, kernel = rows[selected][4]
    label(root, 1050, 222, 26, release, ink)
    if kernel:
        label(root, 1480, 221, 24, "Linux " + kernel, ink, **{"text-anchor": "end"})
    # 上方是未选中列表，下方是五个选中态切片。固件无需字体或 SVG 解析器。
    for i, (number, _, date, time, _) in enumerate(rows):
        for active in (False, True):
            y = (1000 + 104 * i if active else 268 + 113 * i) - 268
            row = ET.SubElement(root, SVG + "g", transform=f"translate(0 {y})")
            state = "active" if active else "normal"
            fg = root.get("data-on-" + state)
            ET.SubElement(row, SVG + "rect", x="820", y="268", width="664", height="104",
                          rx="52" if active else "19", fill=root.get("data-" + state))
            label(row, 862, 335, 42 if number < 10000 else 32, number, fg, **{"font-weight": "bold"})
            label(row, 1015, 329, 25, date, fg)
            label(row, 1124, 329, 25, time, fg)
            if i == selected:
                ET.SubElement(row, SVG + "use", {"{http://www.w3.org/1999/xlink}href": "#badge"})
            if active:
                ET.SubElement(row, SVG + "use", {"{http://www.w3.org/1999/xlink}href": "#arrow"})
    png = subprocess.check_output(["rsvg-convert"], input=ET.tostring(root, encoding="utf-8"))
    raw = subprocess.check_output(["magick", "png:-", "-depth", "8", "BGRA:-"], input=png)
    if len(raw) != 1600 * 1520 * 4:
        raise ValueError("Warden 菜单渲染尺寸不符")
    # 仅存储切片的有效区域。
    return raw[:6400000] + b"".join(raw[(y*1600+820)*4:(y*1600+1484)*4] for y in range(1000, 1520))


def install(esp, binary):
    dest = esp / "EFI/warden"
    dest.mkdir(parents=True, exist_ok=True)
    rows, selected = entries(esp)
    with tempfile.TemporaryDirectory(dir=dest) as temp:
        catalog = Path(temp) / "menu.dat"
        with catalog.open("wb") as f:
            ids = [row[1].encode("ascii") for row in rows] + [b""] * (5 - len(rows))
            f.write(struct.pack("<8sII" + "80s"*5, b"WRDN0001", len(rows), selected, *ids))
            for phase in PHASES:
                f.write(frame(phase, rows, selected))
            f.flush()
            os.fsync(f.fileno())
        program = Path(temp) / "wardenx64.efi"
        program.write_bytes(binary.read_bytes())
        catalog.replace(dest / catalog.name)
        program.replace(dest / program.name)


if __name__ == "__main__":
    install(Path(sys.argv[1]), Path(sys.argv[2]))
