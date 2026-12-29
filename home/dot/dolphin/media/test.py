"""在隔离的 HOME 内验证实码转换，不连接通知服务。"""

import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import tempfile
from unittest.mock import patch

import convert


def probe(path):
    return json.loads(subprocess.check_output([
        ffprobe, "-v", "error", "-show_streams", "-of", "json", path
    ]))["streams"]


def run(*selection, error=None):
    result = subprocess.run(
        [sys.executable, "-I", script, ffmpeg, shutil.which("true"), *selection],
        capture_output=True, text=True, timeout=15,
    )
    assert result.returncode == (1 if error else 0), result.stderr
    assert (error or "已保存副本") in result.stderr, result.stderr


def generate(path, *inputs):
    subprocess.run([ffmpeg, "-v", "error", "-f", "lavfi", "-i", *inputs,
                    "-threads", "1", path], check=True)


def check(home):
    os.environ["HOME"] = str(home)
    png = home / "-合成 #50%.png"
    generate(png, "color=blue:s=1000x2000", "-frames:v", "1")
    original = png.read_bytes()
    run("webp", png.as_uri())
    webp = home / "-合成 #50%-converted.webp"
    assert probe(webp)[0]["codec_name"] == "webp"
    run("resize", png)
    image = probe(home / "-合成 #50%-1920.png")[0]
    assert (image["width"], image["height"]) == (960, 1920)

    for audio in (False, True):
        movie = home / f"sample-{audio}.mkv"
        inputs = ["color=red:s=160x90:d=1"]
        if audio:
            inputs += ["-f", "lavfi", "-i", "anullsrc=d=1"]
        generate(movie, *inputs)
        run("mp4", movie)
        streams = probe(home / f"sample-{audio}-compatible.mp4")
        assert [s["codec_name"] for s in streams] == (["h264", "aac"] if audio else ["h264"])
        assert streams[0]["pix_fmt"] == "yuv420p"
        assert abs(float(streams[0]["duration"]) - 1) < 0.1

    webp.write_bytes(b"existing")
    run("webp", png, error="同名文件")
    assert webp.read_bytes() == b"existing"
    bad = home / "bad.png"
    bad.write_bytes(b"invalid")
    run("webp", bad, error="转换失败")
    assert bad.read_bytes() == b"invalid" and not (home / "bad-converted.webp").exists()
    link = home / "link.png"
    link.symlink_to(png)
    folder = home / "dir"
    folder.symlink_to(home)
    fifo = home / "fifo.png"
    os.mkfifo(fifo)
    for args in [(), (png, png), ("https://example.invalid/x.png",), ("file://host/x.png",),
                 (link,), (folder / png.name,), (fifo,), (home / "Cloud/x.png",),
                 (home / "../x.png",), ("relative.png",)]:
        run("webp", *args, error="无法转换")
    with socket.socket(socket.AF_UNIX) as lock:
        lock.bind(f"\0warden-dolphin-media-{os.getuid()}")
        run("webp", png, error="等待当前任务")
    with patch.object(convert, "mount_id", side_effect=[base_mount, "other"]):
        try:
            convert.convert(ffmpeg, "webp", str(png), lambda *_: None)
        except ValueError:
            pass
        else:
            raise AssertionError("未拒绝跨挂载输入")
    assert png.read_bytes() == original


script = Path(__file__).with_name("convert.py")
ffmpeg, ffprobe = shutil.which("ffmpeg"), shutil.which("ffprobe")
assert ffmpeg and ffprobe
work = script.parent / "work"
work.mkdir(exist_ok=True)
with tempfile.TemporaryDirectory(dir=work) as directory:
    with open(script, "rb") as source:
        base_mount = convert.mount_id(source.fileno())
    check(Path(directory))
print("媒体转换、来源保护和拒绝路径验证通过")
