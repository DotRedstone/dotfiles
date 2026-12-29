"""离线回放 warden.script 的开机绘制部分，不启动 Plymouth。"""

import json
import math
import re
import subprocess
from functools import cache
from pathlib import Path

from PySide6.QtCore import QRectF, Qt
from PySide6.QtGui import QFont, QFontMetrics, QImage, QPainter
from PySide6.QtQml import QJSEngine

HERE = Path(__file__).resolve().parent
BOOT = HERE.parent
ASSETS = BOOT.parents[1] / "desktop/warden-live/assets"
MESSAGE = "Preparing preview environment  ·  " * 5


@cache
def raster(name):
    # 按 live.nix 中的尺寸栅格化，色条和面板从同一份声明读取。
    if name == "text":
        font = QFont("Sans Serif")
        font.setPixelSize(22)
        metrics = QFontMetrics(font)
        image = QImage(metrics.horizontalAdvance(MESSAGE), metrics.height(), QImage.Format_ARGB32)
        image.fill(Qt.transparent)
        with QPainter(image) as p:
            p.setFont(font)
            p.setPen(Qt.white)
            p.drawText(image.rect(), Qt.AlignCenter, MESSAGE)
        return image
    if name in ("track", "fill", "panel"):
        pattern = rf"pill '(#\w+)' (\d+) (\d+) (\d+) > {name}\.png"
        color, w, h, radius = re.search(pattern, (BOOT / "live.nix").read_text()).groups()
        svg = (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}">'
            f'<rect width="100%" height="100%" rx="{radius}" fill="{color}"/></svg>'
        ).encode()
    else:
        w, h = {"flower": (384, 384), "snowflake": (288, 288)}.get(name, (1920, 1080))
        svg = (ASSETS / f"{name}.svg").read_bytes()
        if name == "flower":
            svg = svg.replace(b"#cec0ec", b"#fffafd")
    png = subprocess.run(
        ["rsvg-convert", "-w", str(w), "-h", str(h)], input=svg, stdout=subprocess.PIPE, check=True
    ).stdout
    image = QImage.fromData(png)
    assert not image.isNull(), name
    return image


def render(width, height, phase, sprites):
    image = QImage(width, height, QImage.Format_ARGB32)
    image.fill(Qt.transparent)
    with QPainter(image) as p:
        p.setRenderHint(QPainter.SmoothPixmapTransform)
        for s in sorted(sprites, key=lambda s: s["z"]):
            if not s["opacity"] or "image" not in s:
                continue
            src = s["image"]
            name = src["name"].removesuffix(".png")
            w, h = src["width"], src["height"]
            p.save()
            p.translate(s["x"] + w / 2, s["y"] + h / 2)
            p.rotate(math.degrees(src["angle"]))
            p.setOpacity(s["opacity"])
            p.drawImage(QRectF(-w / 2, -h / 2, w, h), raster(phase if name == "warden-sky" else name))
            p.restore()
    return image


def replay(width, height, phase, keyframes):
    engine = QJSEngine()
    for key, value in {
        "screenWidth": width,
        "screenHeight": height,
        "textWidth": raster("text").width(),
        "textHeight": raster("text").height(),
    }.items():
        engine.globalObject().setProperty(key, value)

    def run(code):
        result = engine.evaluate(code)
        if result.isError():
            raise ValueError(f"{result.toString()} at {result.property('lineNumber').toInt()}")
        return result

    run((HERE / "scene.js").read_text())
    # 当前绘制子集与 JS 共用表达式语法。只转换注释和函数声明，止于通知绘制。
    source, boundary, _ = (BOOT / "warden.script").read_text().partition("fun normal()")
    assert boundary
    run(re.sub(r"(?m)^\s*#.*", "", source).replace("fun ", "function "))
    frames, shots = [], {}
    screen = QRectF(0, 0, width, height)

    def bounds(sprite):
        return QRectF(sprite["x"], sprite["y"], sprite["image"]["width"], sprite["image"]["height"])

    # 中途发送较小的百分比，验证进度不回退。
    run("advance(0, 0.7)")
    for frame in range(1, 65):
        if frame == 12:
            run("advance(1, 0.2)")
        run("tick()")
        sky, flower, flake, track, fill, *_ = sprites = json.loads(run("JSON.stringify(sprites)").toString())
        assert bounds(sky).contains(screen), (phase, screen, "背景未铺满")
        assert screen.contains(bounds(flower)) and screen.contains(bounds(track)), (phase, screen, frame)
        assert bounds(track).contains(bounds(fill)), (phase, screen, frame, "进度越界")
        assert abs(flake["image"]["angle"] - (1 - flower["opacity"]) * 0.55) < 1e-6, "雪花旋转"
        pixels = fill["image"]["width"]
        frames.append([frame, flower["opacity"], flake["opacity"], track["opacity"], fill["opacity"], pixels])
        if frame in keyframes:
            shots[frame] = render(width, height, phase, sprites)
    run('notice("preview")')
    sprites = json.loads(run("JSON.stringify(sprites)").toString())
    panel, label = sprites[-2:]
    assert panel["opacity"] == label["opacity"] == 1
    assert screen.contains(bounds(panel)) and bounds(panel).contains(bounds(label)), "通知文字越界"
    assert 0 < bounds(label).width() <= width * 0.80 and bounds(label).height() > 0
    if "notice" in keyframes:
        shots["notice"] = render(width, height, phase, sprites)
    return frames, shots
