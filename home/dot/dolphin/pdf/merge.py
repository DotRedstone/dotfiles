"""Dolphin 本地 PDF 操作。"""

import os
import re
import stat
import subprocess
import sys
from contextlib import ExitStack
from pathlib import Path
from urllib.parse import unquote, urlsplit

from PyQt6.QtCore import QFile, QIODevice, QMarginsF, QSizeF, Qt
from PyQt6.QtGui import QImageReader, QPageSize, QPainter, QPdfWriter
from PyQt6.QtWidgets import (
    QApplication, QDialog, QHBoxLayout, QLabel, QListWidget, QPushButton, QVBoxLayout,
)

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from cloud_paths import is_cloud_path

LOCAL = {"btrfs", "ext4", "xfs", "f2fs", "tmpfs", "zfs"}
FORMATS = {".png": b"png", ".jpg": b"jpeg", ".jpeg": b"jpeg"}


def selection(mode, args):
    if mode not in ("images", "pdf") or len(args) < 2:
        raise ValueError("请选择至少两个 PDF 或至少两张 PNG、JPEG 图片。")
    paths = []
    for arg in args:
        if arg.startswith("file:"):
            url = urlsplit(arg)
            if url.netloc or url.query or url.fragment:
                raise ValueError("仅支持本机文件。")
            arg = unquote(url.path, errors="strict")
        path = Path(arg)
        if (path.anchor != "/" or ".." in path.parts or not arg.isprintable()
                or is_cloud_path(path)):
            raise ValueError("请选择本地文件，排除云盘、远程地址和异常路径。")
        if path.suffix.lower() not in (FORMATS if mode == "images" else {".pdf"}):
            raise ValueError(f"文件类型不匹配：{path.name}")
        paths.append(path)

    def key(path):
        parts = re.split(r"(\d+)", path.name.casefold())
        return [int(s) if i % 2 else s for i, s in enumerate(parts)], str(path)

    return sorted(paths, key=key)


def mount_types():
    with open("/proc/self/mountinfo", "rb") as mounts:
        return {line.split()[0]: line.split(b" - ", 1)[1].split()[0].decode()
                for line in mounts}


def pin(stack, path, mounts, destination):
    # 逐级固定目录，避免经符号链接进入云盘。O_PATH 不读取文件内容或打开设备。
    with ExitStack() as traversal:
        fd = None
        for part in path.parts:
            parent = fd
            fd = os.open(part, os.O_PATH | os.O_NOFOLLOW, dir_fd=parent)
            traversal.callback(os.close, fd)
            info = Path(f"/proc/self/fdinfo/{fd}").read_bytes()
            mount = re.search(rb"^mnt_id:\s*(\d+)", info, re.M)
            if not mount or mounts.get(mount[1]) not in LOCAL:
                raise ValueError("不支持网络、云盘或未知挂载。请先复制到本地。")
            kind = os.fstat(fd).st_mode
            if stat.S_ISLNK(kind):
                raise ValueError(f"不支持符号链接：{path}")
        if not stat.S_ISREG(kind):
            raise ValueError(f"请选择普通文件：{path}")
        if destination:
            directory = os.dup(parent)
            stack.callback(os.close, directory)
        source = os.dup(fd)
        stack.callback(os.close, source)
        return directory if destination else None, source


def fd_path(fd):
    return f"/proc/self/fd/{fd}"


def pages(fd, name):
    result = subprocess.run(["pdfinfo", fd_path(fd)], pass_fds=(fd,), capture_output=True,
                            env={**os.environ, "LC_ALL": "C"})
    count = re.search(rb"^Pages:\s+(\d+)", result.stdout, re.M)
    if result.returncode or not count or not int(count[1]) or b"Syntax Error" in result.stderr:
        raise ValueError(f"无法读取 {name}，请检查 PDF 是否损坏或加密。")
    return int(count[1])


def images_to_pdf(inputs, out):
    device = QFile()
    if not device.open(out, QIODevice.OpenModeFlag.WriteOnly):
        raise OSError(device.errorString())
    writer = QPdfWriter(device)
    writer.setResolution(144)
    painter = QPainter()
    try:
        for path, fd in inputs:
            reader = QImageReader(fd_path(fd), FORMATS[path.suffix.lower()])
            reader.setAutoDetectImageFormat(False)
            reader.setAutoTransform(True)
            image = reader.read()
            if image.isNull():
                raise ValueError(f"图片损坏、尺寸过大或格式不符：{path.name}")
            size = QPageSize(QSizeF(image.size()) / 2, QPageSize.Unit.Point,
                             "", QPageSize.SizeMatchPolicy.ExactMatch)
            if not writer.setPageSize(size) or not writer.setPageMargins(QMarginsF()):
                raise ValueError(f"无法设置页面尺寸：{path.name}")
            if not (writer.newPage() if painter.isActive() else painter.begin(writer)):
                raise OSError("无法写入 PDF 页面。")
            painter.drawImage(0, 0, image)
    finally:
        if painter.isActive():
            painter.end()
    del writer
    if not device.flush() or device.error() != QFile.FileError.NoError:
        raise OSError(device.errorString())
    device.close()


def combine(mode, args, confirm):
    paths = selection(mode, args)
    mounts = mount_types()
    with ExitStack() as stack:
        pinned = [pin(stack, path, mounts, i == 0) for i, path in enumerate(paths)]
        directory = pinned[0][0]
        inputs = [(path, fd) for path, (_, fd) in zip(paths, pinned)]
        stem = "图片合集" if mode == "images" else "合并文档"
        for number in range(1, 10001):
            name = f"{stem}.pdf" if number == 1 else f"{stem} ({number}).pdf"
            try:
                os.stat(name, dir_fd=directory, follow_symlinks=False)
            except FileNotFoundError:
                break
        else:
            raise ValueError("同名文件过多，请先整理输出目录。")
        target = paths[0].with_name(name)
        if not confirm(paths, target):
            return None

        # 匿名临时文件仅在校验通过后链接到预览名称，并发创建同名文件时保留先到者。
        out = os.open(".", os.O_RDWR | os.O_TMPFILE, 0o600, dir_fd=directory)
        stack.callback(os.close, out)
        if mode == "images":
            images_to_pdf(inputs, out)
            expected = len(inputs)
        else:
            expected = sum(pages(fd, path.name) for path, fd in inputs)
            fds = [fd for _, fd in inputs] + [out]
            result = subprocess.run(["pdfunite", *map(fd_path, fds)], pass_fds=fds,
                                    capture_output=True)
            if result.returncode or b"Syntax Error" in result.stderr:
                raise ValueError("合并失败，请检查 PDF 是否加密、损坏或磁盘空间不足。")
        os.fsync(out)
        if pages(out, name) != expected:
            raise ValueError("输出页数不符，已取消保存。")
        try:
            os.link(fd_path(out), name, dst_dir_fd=directory)
        except FileExistsError:
            raise ValueError("预览后出现同名文件，请重新选择并确认。") from None
        return target


def dialog(title, message, paths=()):
    window = QDialog()
    window.setWindowTitle(title)
    window.setMinimumWidth(480)
    window.setStyleSheet("""
        QListWidget { background: palette(alternate-base); border: none;
                      border-radius: 20px; padding: 8px; }
        QListWidget::item { padding: 10px; border-radius: 12px; }
        QPushButton { border: none; padding: 10px 22px; border-radius: 20px;
                      min-height: 20px; color: palette(highlight); }
        QPushButton:hover { background: palette(alternate-base); }
        QPushButton#action { background: palette(highlight); color: palette(highlighted-text); }
        QPushButton:focus { border: 2px solid palette(text); padding: 8px 20px; }
        QPushButton:pressed { border-radius: 12px; }
    """)
    layout = QVBoxLayout(window)
    layout.setContentsMargins(24, 24, 24, 20)
    layout.setSpacing(16)
    heading = QLabel(title)
    font = heading.font()
    font.setPointSizeF(max(16, font.pointSizeF() * 1.5))
    heading.setFont(font)
    layout.addWidget(heading)
    if paths:
        order = QListWidget()
        order.setAccessibleName("合并顺序")
        order.setTextElideMode(Qt.TextElideMode.ElideNone)
        for i, path in enumerate(paths, 1):
            order.addItem(f"{i:02}    {path.name}  ·  {path.parent}")
        layout.addWidget(order)
        window.resize(640, 460)
    detail = QLabel()
    detail.setTextFormat(Qt.TextFormat.PlainText)
    detail.setWordWrap(True)
    detail.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
    detail.setText(message)
    layout.addWidget(detail)
    buttons = QHBoxLayout()
    buttons.addStretch()
    if paths:
        cancel = QPushButton("取消")
        cancel.clicked.connect(window.reject)
        cancel.setDefault(True)
        buttons.addWidget(cancel)
    action = QPushButton("生成 PDF" if paths else "知道了")
    action.setObjectName("action")
    action.clicked.connect(window.accept)
    buttons.addWidget(action)
    layout.addLayout(buttons)
    return window.exec() == QDialog.DialogCode.Accepted


def preview(paths, target):
    return dialog(f"确认合并顺序 · {len(paths)} 个文件", f"另存为\n{target}", paths)


if __name__ == "__main__":
    app = QApplication(["dolphin-pdf"])
    try:
        output = combine(sys.argv[1], sys.argv[2:], preview)
    except OSError as error:
        dialog("未生成 PDF", f"请检查文件权限、磁盘空间及文件系统是否支持匿名临时文件。\n{error}")
        sys.exit(1)
    except (ValueError, IndexError) as error:
        dialog("未生成 PDF", str(error))
        sys.exit(1)
    if output:
        dialog("PDF 已保存", str(output))
