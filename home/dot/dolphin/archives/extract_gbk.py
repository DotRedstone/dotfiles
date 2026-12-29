"""Dolphin 本地 ZIP 菜单，仅对没有 UTF-8 标记的文件名使用 GBK。"""

import ctypes
import errno
import os
import secrets
import shutil
import signal
import stat
import subprocess
import sys
import zipfile
import zlib
from contextlib import ExitStack, contextmanager
from pathlib import Path, PureWindowsPath

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from cloud_paths import is_cloud_path

DIRECTORY = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW
RENAME_NOREPLACE = 1


class Refused(Exception):
    pass


@contextmanager
def directory(name, parent=None):
    fd = os.open(name, DIRECTORY, dir_fd=parent)
    try:
        yield fd
    finally:
        os.close(fd)


def validate(archive, parent):
    entries = archive.infolist()
    if not entries or len(entries) > 10000:
        raise Refused("压缩包为空或条目超过 10000 个。")

    seen = set()
    total = 0
    for item in entries:
        # zipfile 可能截断 NUL 或用 Unicode 扩展字段替换原始名称。
        name = item.filename
        path = name.removesuffix("/")
        parts = path.split("/")
        if (
            name != item.orig_filename
            or "\\" in path
            or PureWindowsPath(path).drive
            or len(parts) > 64
            or any(part in ("", ".", "..") for part in parts)
        ):
            raise Refused("压缩包内含不安全或含义不明确的路径。")
        if path in seen:
            raise Refused("压缩包内有重名条目。")
        seen.add(path)

        kind = stat.S_IFMT(item.external_attr >> 16)
        expected = stat.S_IFDIR if item.is_dir() else stat.S_IFREG
        if (
            kind not in (0, expected)
            or item.external_attr & stat.FILE_ATTRIBUTE_REPARSE_POINT
            or (item.is_dir() and item.file_size)
        ):
            raise Refused("不支持链接、特殊文件或类型不一致的条目。")
        if item.flag_bits & 1 or item.compress_type not in (
            zipfile.ZIP_STORED,
            zipfile.ZIP_DEFLATED,
        ):
            raise Refused(
                "加密或特殊压缩方式请用 Ark 解压到空目录。"
                "取消或出错后可能留下部分文件。"
            )
        total += item.file_size

    if total + 16 * 1024**2 > shutil.disk_usage(parent).free:
        raise Refused("可用空间不足，请腾出空间后重试。")


def unpack(archive, root):
    for item in archive.infolist():
        parts = item.filename.removesuffix("/").split("/")
        # 从私有目录逐层打开，不跟随任何路径分量中的链接。
        with ExitStack() as stack:
            fd = root
            for part in parts if item.is_dir() else parts[:-1]:
                try:
                    os.mkdir(part, 0o700, dir_fd=fd)
                except FileExistsError:
                    pass
                fd = stack.enter_context(directory(part, fd))

            with archive.open(item) as src:
                if item.is_dir():
                    src.read(1)
                    continue
                flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW
                with os.fdopen(
                    os.open(parts[-1], flags, 0o600, dir_fd=fd), "wb"
                ) as dst:
                    shutil.copyfileobj(src, dst)
                    if dst.tell() != item.file_size:
                        raise zipfile.BadZipFile("size mismatch")


def publish(stage, parent, name):
    # 普通 rename 可以替换并发创建的空目录。文件系统不支持原子拒绝覆盖时直接失败。
    rename = ctypes.CDLL(None, use_errno=True).renameat2
    rename.argtypes = [
        ctypes.c_int,
        ctypes.c_char_p,
        ctypes.c_int,
        ctypes.c_char_p,
        ctypes.c_uint,
    ]
    if rename(stage, b"out", parent, os.fsencode(name), RENAME_NOREPLACE):
        code = ctypes.get_errno()
        raise OSError(code, os.strerror(code))


def same_directory(parent, name, fd):
    try:
        current = os.stat(name, dir_fd=parent, follow_symlinks=False)
    except FileNotFoundError:
        return False
    return os.path.samestat(current, os.fstat(fd))


def extract_new(archive, parent, destination):
    validate(archive, parent)
    stage_name = ".extract-gbk-" + secrets.token_hex(12)
    os.mkdir(stage_name, 0o700, dir_fd=parent)
    with directory(stage_name, parent) as stage:
        info = os.fstat(stage)
        if info.st_uid != os.geteuid():
            raise Refused("临时目录所有者不匹配。")
        try:
            if info.st_mode & 0o077:
                raise Refused("当前文件系统无法建立私有临时目录。")
            os.mkdir("out", 0o700, dir_fd=stage)
            with directory("out", stage) as root:
                try:
                    unpack(archive, root)
                    if not same_directory(stage, "out", root):
                        raise Refused("临时目录已被移走或替换。")
                    publish(stage, parent, destination)
                except BaseException:
                    if same_directory(stage, "out", root):
                        shutil.rmtree("out", dir_fd=stage)
                    raise
        finally:
            # 父目录中的临时名称可能被移走或复用，不能按该名称递归删除。
            if same_directory(parent, stage_name, stage):
                os.rmdir(stage_name, dir_fd=parent)


def local_source(stack, source):
    # file: 也可能指向云盘。逐级检查挂载并固定文件，再通过描述符读取。
    with open("/proc/self/mountinfo", "rb") as mounts:
        local = {
            row.split()[0] for row in mounts
            if row.split(b" - ", 1)[1].split()[0]
            in {b"btrfs", b"ext4", b"xfs", b"f2fs", b"tmpfs", b"zfs"}
        }
    fd = None
    for part in source.parts:
        parent = fd
        fd = os.open(part, os.O_PATH | os.O_NOFOLLOW, dir_fd=parent)
        stack.callback(os.close, fd)
        info = Path(f"/proc/self/fdinfo/{fd}").read_bytes().splitlines()
        if not any(line.startswith(b"mnt_id:") and line.split()[1] in local for line in info):
            raise Refused("不支持网络、云盘或未知挂载。请先复制到本地。")
        if stat.S_ISLNK(os.fstat(fd).st_mode):
            raise Refused("不支持符号链接。")
    if not stat.S_ISREG(os.fstat(fd).st_mode):
        raise Refused("请选择普通文件。")
    return parent, fd


def extract(source):
    if (
        source.anchor != "/"
        or ".." in source.parts
        or is_cloud_path(source)
        or source.suffix.lower() != ".zip"
        or source.stem in (".", "..")
        or is_cloud_path(source.with_suffix(""))
    ):
        raise Refused("请仅选择一个本地 ZIP 文件。")

    with ExitStack() as stack:
        parent, fd = local_source(stack, source)
        try:
            os.stat(source.stem, dir_fd=parent, follow_symlinks=False)
        except FileNotFoundError:
            pass
        else:
            raise FileExistsError

        with open(f"/proc/self/fd/{fd}", "rb") as handle:
            with zipfile.ZipFile(handle, metadata_encoding="gbk") as archive:
                extract_new(archive, parent, source.stem)


def main(notifier, source):
    try:
        extract(Path(source))
    except Refused as error:
        message = str(error)
    except FileExistsError:
        message = "目标已存在或包内路径冲突，未覆盖已有内容。"
    except (
        zipfile.BadZipFile,
        UnicodeError,
        NotImplementedError,
        EOFError,
        zlib.error,
    ):
        message = "ZIP 已损坏、编码不匹配或格式不支持。"
    except OSError as error:
        message = (
            "写入空间不足。"
            if error.errno == errno.ENOSPC
            else "请检查文件类型、权限和文件系统支持。"
        )
    else:
        return 0

    print(message, file=sys.stderr)
    subprocess.run(
        [notifier, "-i", "dialog-error", "GBK 解压失败", message], check=False
    )
    return 1


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(2)
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    sys.exit(main(*sys.argv[1:]))
