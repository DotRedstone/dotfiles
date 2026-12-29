"""对真实主题做离屏截图及几何检查，启动画面使用绘制指令回放。"""

import argparse
import fnmatch
import json
import re
import sys
from pathlib import Path

from PySide6.QtCore import QObject, Qt, QThreadPool, QUrl, qVersion
from PySide6.QtGui import QColor, QGuiApplication, QImage, QPainter
from PySide6.QtQml import QQmlEngine
from PySide6.QtQuick import QQuickView

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / "boot/warden/preview"))
import splash

HOURS = {"Dawn": 7, "Noon": 12, "Sunset": 18, "Night": 21}
SIZES = [(1280, 720), (1920, 1200), (1024, 768), (720, 1080), (768, 1024)]
errors = []


def check(ok, message):
    if not ok:
        errors.append(message)


def check_hours(fixture, main):
    # 仅读取 case 表，绝不执行包含运行时链接操作的脚本。
    phases = (splash.BOOT / "phase.sh").read_text()
    rules = re.findall(r"^\s*([\d|*\[\]-]+)\) phase=(\w+)", phases, re.MULTILINE)
    for hour in range(24):
        fixture.setProperty("hour", hour)
        utc = f"{(hour - 8) % 24:02}"
        boot = next(
            name for mask, name in rules if any(fnmatch.fnmatchcase(utc, part) for part in mask.split("|"))
        )
        expected = (
            "Night" if hour < 5 or hour >= 20 else "Dawn" if hour < 8 else "Noon" if hour < 17 else "Sunset"
        )
        check(main.property("phase") == boot == expected, f"{hour}:00 时段不一致")


def login(view, phase, width, height, stress):
    view.setInitialProperties({"hour": HOURS[phase], "stress": stress})
    view.setSource(QUrl.fromLocalFile(str(HERE / "Fixture.qml")))
    fixture = view.rootObject()
    if not fixture:
        raise RuntimeError(view.errors())
    (main,) = fixture.childItems()
    ctx = QQmlEngine.contextForObject(main.childItems()[-1])
    canvas, card, users, session = map(ctx.objectForName, ("canvas", "card", "users", "session"))
    if phase == "Dawn" and width == 1280:
        check_hours(fixture, main)
        fixture.setProperty("hour", HOURS[phase])
    view.resize(width, height)
    tag = f"{phase}-{width}x{height}"
    # 固定时钟和动画起点，保留夜间流星最高亮度，避免按机器速度取帧。
    (timer,) = [x for x in main.children() if x.inherits("QQmlTimer")]
    timer.setProperty("running", False)
    lake = main.childItems()[0]
    (scene,) = lake.childItems()
    clouds, water, meteor = scene.childItems()
    check(
        clouds.isVisible() == (phase != "Night")
        and meteor.isVisible() == (phase == "Night")
        and water.isVisible(),
        f"{tag} 动效层",
    )
    timing = {}
    for obj in lake.findChildren(QObject):
        if obj.inherits("QQuickSequentialAnimation"):
            durations = tuple(step.property("duration") for step in obj.children())
            timing[durations] = obj.property("running")
            check(obj.property("loops") < 0, f"{tag} 循环")
            obj.setProperty("running", False)
    check(
        timing
        == {
            (3400, 18000, 3400, 18000): phase != "Night",
            (1150, 1150, 16600): True,
            (1250, 17500): phase == "Night",
        },
        f"{tag} 动效 {timing}",
    )
    meteor.setProperty("flight", 0.5)
    if stress:
        main.setProperty("errorText", "预览状态 · " * 10)
    view.show()
    QGuiApplication.processEvents()
    image = view.grabWindow()
    check(image.width() == width and image.height() == height, f"{tag} 截图尺寸")
    check(
        main.property("phase") == phase and scene.property("source").fileName() == phase + ".svg",
        f"{tag} 背景",
    )
    check(scene.width() >= width and scene.height() >= height, f"{tag} 覆盖")
    check(main.property("tall") == (width / height < 1.14), f"{tag} 布局方向")
    check(
        abs(canvas.width() * canvas.scale() - width) < 0.01
        and abs(canvas.height() * canvas.scale() - height) < 0.01,
        f"{tag} 画布缩放",
    )
    left = session.parentItem()
    keyboard = left.childItems()[1]
    (key_label,) = [
        item
        for item in keyboard.findChildren(QObject)
        if item.property("text") == keyboard.property("text") and item.property("truncated") is not None
    ]
    check(key_label.property("truncated") == stress, f"{tag} 布局名省略")
    right = canvas.childItems()[-1]
    gap = right.x() - left.x() - left.width()
    check(gap >= 12, f"{tag} 底栏净距 {gap:.1f}")
    clock = canvas.childItems()[1]
    check(
        0 <= card.x() <= canvas.width() - card.width()
        and 0 <= card.y() <= left.y() - card.height()
        and not card.mapRectToItem(canvas, card.boundingRect()).intersects(
            clock.mapRectToItem(canvas, clock.boundingRect())
        ),
        f"{tag} 卡片越界或遮挡",
    )
    if main.property("tall"):
        if phase == "Sunset":
            check(clouds.opacity() <= 0.3, f"{tag} 暮云遮挡时钟")
        if phase == "Night":
            check(0 < meteor.opacity() <= 0.45, f"{tag} 流星遮挡时钟")
    for choice in (users, session):
        label = choice.property("contentItem")
        check(label.property("truncated") == stress, f"{tag} 选择框省略")
    if stress:
        (status,) = [x for x in card.childItems() if x.property("text") == main.property("errorText")]
        check(status.width() <= card.width() and status.property("truncated"), f"{tag} 状态文字越界")
    return image, {"gap": round(gap, 2), "unit": round(canvas.scale(), 4), "stress": stress}


def save(image, path):
    if not image.save(str(path)):
        raise OSError(path)


def sheet(rows, path):
    result = QImage(1280, 360 * len(rows), QImage.Format_RGB32)
    with QPainter(result) as p:
        for row, pair in enumerate(rows):
            for col, image in enumerate(pair):
                p.drawImage(col * 640, row * 360, image.scaledToWidth(640, Qt.SmoothTransformation))
    save(result, path)


def comparison(before, out):
    # 使用原尺寸裁片，按行对比暮色、夜间、状态栏、底栏和启动首帧。
    crops = [
        ("Sunset-720x1080-login", 0, 80, 220),
        ("Night-720x1080-login", 0, 100, 220),
        ("Sunset-720x1080-login", 0, 685, 180),
        ("Sunset-720x1080-login", 0, 970, 110),
        ("Dawn-1280x720-boot-1", 280, 460, 210),
    ]
    result = QImage(1456, 48 + sum(h + 8 for _, _, _, h in crops), QImage.Format_RGB32)
    result.fill(QColor("#151318"))
    with QPainter(result) as p:
        p.setPen(Qt.white)
        font = p.font()
        font.setPixelSize(20)
        p.setFont(font)
        for x, title, directory in ((0, "基线", before), (736, "当前", out)):
            p.drawText(x + 330, 32, title)
            y = 48
            for name, left, top, h in crops:
                image = QImage(str(directory / (name + ".png")))
                if image.isNull():
                    raise ValueError(f"缺少对照截图 {directory}/{name}.png")
                p.drawImage(x, y, image.copy(left, top, 720, h))
                y += h + 8
    save(result, out / "comparison.png")


def run(out, before):
    out.mkdir(exist_ok=True, parents=True)
    app = QGuiApplication([])
    if app.platformName() != "offscreen" or not __debug__:
        raise RuntimeError("请通过 run.sh 在非优化模式运行离屏测试")
    QThreadPool.globalInstance().setMaxThreadCount(1)
    report = {"qt": qVersion(), "hours": 24, "cases": {}, "errors": errors}
    report["intro_columns"] = ["frame", "flower", "flake", "track", "fill", "pixels"]
    rows = []
    for width, height in SIZES:
        for phase in HOURS:
            tag = f"{phase}-{width}x{height}"
            view = QQuickView()
            view.engine().warnings.connect(lambda warnings: errors.extend(w.toString() for w in warnings))
            view.setResizeMode(QQuickView.SizeRootObjectToView)
            image, metrics = login(view, phase, width, height, width in (720, 1024))
            save(image, out / f"{tag}-login.png")
            view.close()
            del view
            keyframes = {64}
            if phase == "Dawn" and width == 1280:
                keyframes.update([1, 7, 14, 28, "notice"])
            if width == 720:
                keyframes.add("notice")
            frames, shots = splash.replay(width, height, phase, keyframes)
            for frame, shot in shots.items():
                save(shot, out / f"{tag}-boot-{frame}.png")
            if width == 1280:
                rows.append((image, shots[64]))
            check(
                all(abs(f - (1 - max(0, 1 - n / 28) ** 3)) < 1e-6 for n, f, *_ in frames), f"{tag} 入场节奏"
            )
            pixels = [row[-1] for row in frames]
            target = round(int(min(width * 0.32, height * 0.20)) * 0.7)
            check(pixels == sorted(pixels) and abs(pixels[-1] - target) <= 1, f"{tag} 进度回退或未收敛")
            metrics["intro"] = [frames[n - 1] for n in (1, 7, 14, 28, 64)]
            report["cases"][tag] = metrics
            check(
                all(f == bar == fill and snow == f * f for _, f, snow, bar, fill, _ in frames),
                f"{tag} 进度与轨道淡入不同步",
            )
    sheet(rows, out / "phases.png")
    if before:
        comparison(before, out)
    (out / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print(f"Qt {qVersion()} | {len(report['cases'])} cases | {len(errors)} errors | {out.resolve()}")
    if errors:
        raise SystemExit("\n".join(errors))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", nargs="?", type=Path, default=HERE / "result-preview")
    parser.add_argument("--before", type=Path, help="已有基线截图目录")
    args = parser.parse_args()
    if args.before and args.before.resolve() == args.out.resolve():
        parser.error("基线和输出目录必须不同")
    run(args.out, args.before)
