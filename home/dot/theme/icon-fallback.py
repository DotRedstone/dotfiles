"""按主题继承顺序压缩 SVG 回退集，避免 GTK 枚举重复的尺寸和缩放目录。"""
import configparser
import json
import os
import re
from pathlib import Path
import sys


def build(target, sources):
    chosen = {}
    for source in sources:
        index = configparser.RawConfigParser(strict=False)
        index.read(source / "index.theme")
        theme = index["Icon Theme"]
        dirs = theme["Directories"].split(",") + theme.get("ScaledDirectories", "").split(",")

        # 工具栏优先小尺寸轮廓，应用和目录优先大尺寸。保留相同名称的优先主题。
        def distance(name):
            section = index[name]
            ideal = 48 if section.get("Context") in ("Applications", "Places", "MimeTypes") else 22
            return abs(section.getint("Size") - ideal)

        for name in sorted(filter(None, dirs), key=distance):
            folder = source / name
            if folder.is_dir():
                for svg in folder.iterdir():
                    if svg.name.endswith(".svg"):
                        chosen.setdefault(svg.name, (index[name].get("Context", "Status"), svg))
        # 部分发行包存在未列入 index.theme 的目录，也保留其中的独有名称。
        for root, dirs, files in os.walk(source, followlinks=True):
            dirs.sort()
            for filename in sorted(files):
                if filename.endswith(".svg") and filename not in chosen:
                    chosen[filename] = ("Applications", Path(root) / filename)

    sections = {}
    groups = {}
    for filename, (context, svg) in chosen.items():
        if not svg.is_file():
            raise FileNotFoundError(svg)
        directory = "scalable/" + context.lower()
        if directory not in sections:
            (target / directory).mkdir(parents=True)
            sections[directory] = context
        (target / directory / filename).symlink_to(svg)
        name = filename[:-4]
        # 仅按 DMS resolve 的名称规则筛选索引，GTK 仍保留所有文件。
        if not re.fullmatch(r"[A-Za-z0-9_.+-]+", name):
            continue
        # 常见的 folder- 等前缀过于集中，首尾字符组合可以分散这些名称。
        key = name[:1] + name[-1:]
        groups.setdefault(key, {})[name] = directory
    if not sections:
        raise ValueError("未找到回退图标")
    # DMS 保留 XDG 逻辑路径，不能把构建目录或 SVG 链接目标写入索引。
    # 单行交替写入组名和 JSON，QML 只解析实际请求的组。
    fields = []
    for key, entries in sorted(groups.items()):
        fields.extend((key, json.dumps(entries, sort_keys=True, separators=(",", ":"))))
    if fields:
        (target / "dms-index-v1.tsv").write_text("\t".join(fields) + "\n")
    with (target / "index.theme").open("w") as out:
        print("[Icon Theme]", "Name=" + target.name, "Hidden=true", "Inherits=hicolor",
              "Directories=" + ",".join(sorted(sections)), sep="\n", file=out)
        for directory, context in sorted(sections.items()):
            print("", f"[{directory}]", "Context=" + context, "Type=Scalable", "Size=32",
                  "MinSize=8", "MaxSize=512", sep="\n", file=out)


if __name__ == "__main__":
    build(Path(sys.argv[1]), [Path(p) for p in sys.argv[2:]])
