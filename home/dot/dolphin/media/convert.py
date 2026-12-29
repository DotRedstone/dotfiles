"""Dolphin 单文件转换。仅允许 FFmpeg 通过标准输入、输出访问媒体。"""

import html
import os
import re
import socket
import stat
import subprocess
import sys
from contextlib import ExitStack
from pathlib import Path
from urllib.parse import unquote, urlsplit

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from cloud_paths import is_cloud_path

IMAGES = {".jpeg": "jpeg_pipe", ".jpg": "jpeg_pipe", ".png": "png_pipe", ".webp": "webp_pipe"}
VIDEOS = {".mp4": "mov", ".mov": "mov", ".mkv": "matroska", ".webm": "matroska"}
SUFFIX = {"webp": "-converted.webp", "resize": "-1920.png", "mp4": "-compatible.mp4"}


def selection(value):
    if value.startswith("file:///"):
        if any(c in value for c in "\r\n\t"):
            raise ValueError
        url = urlsplit(value)
        if url.netloc or url.query or url.fragment or not url.path.startswith("/"):
            raise ValueError
        value = unquote(url.path, errors="strict")
    home = Path.home()
    path = Path(value)
    if not path.is_relative_to(home) or ".." in path.parts or path == home:
        raise ValueError
    relative = path.relative_to(home)
    if is_cloud_path(path):
        raise ValueError
    return relative


def mount_id(fd):
    for line in Path(f"/proc/self/fdinfo/{fd}").read_text().splitlines():
        if line.startswith("mnt_id:"):
            return line.split()[1]
    raise ValueError


def open_local(stack, relative):
    def pin(name, parent=None):
        fd = os.open(name, os.O_PATH | os.O_NOFOLLOW, dir_fd=parent)
        stack.callback(os.close, fd)
        return fd

    parent = pin(Path.home())
    base = mount_id(parent)
    # 先排除已知挂载点，避免路径查询唤醒远程文件系统。
    prefix = os.fsencode(Path.home()) + b"/"
    target = os.fsencode(Path.home() / relative)
    local = False
    with open("/proc/self/mountinfo", "rb") as mounts:
        for row in mounts:
            fields, fs = row.split(b" - ", 1)
            parts = fields.split()
            if parts[0] == base.encode():
                local = fs.split()[0] in (b"btrfs", b"ext4", b"xfs")
            point = re.sub(rb"\\([0-7]{3})", lambda m: bytes([int(m[1], 8)]), parts[4])
            if point.startswith(prefix) and (
                target == point or target.startswith(point + b"/")
            ):
                raise ValueError
    if not local:
        raise ValueError

    # 逐段固定目录，拒绝符号链接、跨挂载和同设备 bind mount。
    for part in relative.parts[:-1]:
        parent = pin(part, parent)
        if mount_id(parent) != base or not stat.S_ISDIR(os.fstat(parent).st_mode):
            raise ValueError
    source = pin(relative.name, parent)
    info = os.fstat(source)
    if mount_id(source) != base or not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
        raise ValueError
    return parent, stack.enter_context(open(f"/proc/self/fd/{source}", "rb"))


def encode(ffmpeg, action, fmt, source, output):
    args = [
        ffmpeg, "-nostdin", "-v", "error", "-xerror", "-filter_threads", "1",
        "-protocol_whitelist", "fd", "-threads", "2", "-f", fmt, "-i", "fd:",
        "-map", "0:V:0", "-map_metadata", "-1", "-map_chapters", "-1", "-threads:v", "2",
    ]
    if action == "mp4":
        args += [
            "-map", "0:a:0?", "-vf", "pad=ceil(iw/2)*2:ceil(ih/2)*2",
            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "22",
            "-c:a", "aac", "-ac", "2", "-threads:a", "1", "-f", "mp4",
        ]
    else:
        args += ["-frames:v", "1"]
        if action == "resize":
            args += ["-vf", "scale='min(1920,iw)':'min(1920,ih)':force_original_aspect_ratio=decrease",
                     "-c:v", "png", "-f", "image2pipe"]
        else:
            args += ["-c:v", "libwebp", "-quality", "85", "-f", "webp"]
    subprocess.run(args + ["fd:"], stdin=source, stdout=output, check=True)


def convert(ffmpeg, action, value, notify):
    path = selection(value)
    fmt = (VIDEOS if action == "mp4" else IMAGES).get(path.suffix.lower())
    if not fmt or action not in SUFFIX:
        raise ValueError
    name = path.stem + SUFFIX[action]
    with ExitStack() as stack:
        parent, source = open_local(stack, path)
        before = os.fstat(source.fileno()).st_size
        # 匿名文件在失败退出时自动回收。linkat 只在目标名空闲时发布。
        output = os.open(".", os.O_TMPFILE | os.O_RDWR, 0o600, dir_fd=parent)
        stack.callback(os.close, output)
        notify("正在转换", f"将在原目录创建 {name}")
        encode(ffmpeg, action, fmt, source, output)
        after = os.fstat(output).st_size
        if not after:
            raise ValueError
        os.fsync(output)
        os.link(f"/proc/self/fd/{output}", name, dst_dir_fd=parent)
        notify("已保存副本", f"{name}\n{before:,} → {after:,} 字节")


def main(ffmpeg, notifier, *args):
    def notify(title, message):
        print(title, message, file=sys.stderr)
        try:
            subprocess.run([notifier, "-a", "Dolphin", title, html.escape(message)], timeout=5)
        except (OSError, subprocess.TimeoutExpired):
            pass

    with socket.socket(socket.AF_UNIX) as lock:
        try:
            lock.bind(f"\0warden-dolphin-media-{os.getuid()}")
        except OSError:
            notify("暂时无法转换", "请等待当前任务完成后重试。")
            return 1
        try:
            if len(args) != 2:
                raise ValueError
            convert(ffmpeg, *args, notify)
            return 0
        except FileExistsError:
            notify("未保存副本", "同名文件已存在，请先更名。")
        except ValueError:
            notify("无法转换", "请选择主目录下的单个本地媒体文件，避开挂载目录和链接。")
        except (OSError, subprocess.CalledProcessError):
            notify("转换失败", "原文件已保留，请检查格式、目录权限和可用空间。")
        return 1


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
