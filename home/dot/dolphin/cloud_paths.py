"""Dolphin 本地文件工具共用的云盘入口边界。"""

from pathlib import Path

# 与 s3-mount/folders.nix 的直挂入口对应。掉挂后底层可能仍是可写的本地目录。
CLOUD_ROOTS = {"Cloud", "Documents", "Pictures", "Share", "Videos", "Music", "Archive"}


def is_cloud_path(path):
    # 只比较路径分量，不解析链接或访问挂载点。链接和挂载类型由各工具另行检查。
    try:
        parts = path.relative_to(Path.home()).parts
    except ValueError:
        return False
    return bool(parts) and parts[0] in CLOUD_ROOTS
