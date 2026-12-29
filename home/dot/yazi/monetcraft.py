"""按 Yazi 图标表的语义映射码位，保留 Matugen 配色和未识别规则。"""

import csv
import mimetypes
from pathlib import Path
import re
import sys


def rows(file):
    with file.open(encoding="utf-8") as stream:
        yield from csv.DictReader(stream, delimiter="\t")


def convert(template, bundle):
    if not all((bundle / name).is_file() for name in ("icons.tsv", "codepoints.tsv", "MonetCraftSolid.ttf")):
        return template
    glyphs = {row["name"]: row["character"] for row in rows(bundle / "codepoints.tsv")}
    icons = {row["icon"]: glyphs[row["symbol"]] for row in rows(bundle / "icons.tsv")
             if row.get("context") != "apps"}
    converted = set(glyphs.values())
    dirs = {"Downloads": "download", "Desktop": "desktop", "Movies": "videos",
            ".git": "git", ".github": "git", ".config": "config", "Development": "development"}
    conds = {"dir": "folder", "!dir": "description", "exec": "terminal",
             "link": "link", "orphan": "link_off", "hidden": "visibility_off",
             "sock": "cable", "block": "storage", "char": "keyboard", "fifo": "swap_horiz",
             "sticky": "push_pin", "dummy": "error"}
    exts = {"nix": "mc_snow", "md": "mc_markdown", "sh": "mc_bash", "html": "mc_htm",
            "ts": "mc_ts", "yaml": "data_object", "yml": "data_object", "toml": "tune",
            "txt": "text_snippet", "json": "data_object", "tsx": "mc_jsx"}
    files = {"dockerfile": "mc_container", "makefile": "build", "license": "license",
             "readme": "mc_markdown", ".gitignore": "mc_branch", "flake.nix": "mc_snow"}
    # 文件名和扩展名分别匹配，避免同名键或相同的原始字符混用。
    for symbol, names in {
        "build": ".justfile gnumakefile justfile",
        "data_object": "wrangler.jsonc",
        "database": "prisma.config.mts",
        "group": ".mailmap authors",
        "mc_arch": ".srcinfo pkgbuild",
        "mc_bun": "bun.lock bun.lockb",
        "mc_ex": "mix.lock",
        "mc_go": "go.mod go.sum go.work",
        "mc_gtk": ".gtkrc-2.0 gtkrc",
        "mc_jenkins": "jenkinsfile",
        "mc_kde": "cantorrc kalgebrarc kdeglobals",
        "mc_node": ".nvmrc node_modules",
        "mc_r": "rmd",
        "mc_ruby_gems": "gemfile rakefile",
        "mc_zig": "build.zig.zon",
        "policy": "code_of_conduct",
        "precision_manufacturing": "prusaslicer.ini prusaslicergcodeviewer.ini",
        "security": "security",
        "settings": ".codespellrc .editorconfig .env .nanorc .xresources index.theme vlcrc xorg.conf xsettingsd.conf",
        "terminal": ".xinitrc .xsession",
    }.items():
        files.update(dict.fromkeys(names.split(), symbol))
    # 扩展名别名仅用于直接命中，避免把工具的配置文件误标为脚本。
    ext_aliases = {}
    for symbol, names in {
        "account_tree": "gv",
        "android": "android",
        "backup": "bak",
        "book": "ebook mobi",
        "build": "gnumakefile makefile mk",
        "cached": "cache",
        "calendar_month": "ical icalendar ics ifb",
        "database": "prisma",
        "desktop_windows": "desktop",
        "developer_board": "sv svh vh vhd vhdl",
        "difference": "diff patch",
        "draw": "fodg",
        "edit_document": "fodt",
        "extension": "vsix xpi",
        "folder_zip": "pck",
        "font_download": "eot",
        "http": "http hurl",
        "image": "jxl psb psd xcf",
        "key": "kbx kdb kdbx",
        "lock": "lck lock",
        "manage_search": "query",
        "mc_arduino": "ino",
        "mc_blender": "blend",
        "mc_clojure": "clj cljc cljd cljs edn",
        "mc_cpp": "hh hpp hxx",
        "mc_crystal": "cr",
        "mc_erl": "hrl",
        "mc_ex": "eex exs heex leex",
        "mc_fs": "f# fsi fsscript fsx",
        "mc_gentoo": "ebuild",
        "mc_godot": "gd tres tscn",
        "mc_graphql": "gql",
        "mc_gtk": "gresource",
        "mc_haxe": "hx",
        "mc_hs": "lhs",
        "mc_ipy": "ipynb",
        "mc_js": "cjs",
        "mc_julia": "jl",
        "mc_kt": "kts",
        "mc_lua": "luac luau",
        "mc_markdown": "mdx",
        "mc_ml": "mli",
        "mc_opengl": "frag geom glsl vert",
        "mc_pl": "pm",
        "mc_r": "rmd rproj",
        "mc_rb": "config.ru erb",
        "mc_rs": "rlib",
        "mc_ruby_gems": "gemspec rake",
        "mc_sass": "scss",
        "mc_scala": "sbt",
        "mc_solidity": "sol",
        "mc_svg": "svgz",
        "mc_sw": "swift xcplayground",
        "mc_terraform": "tf tfvars",
        "mc_ts": "cts mts tsconfig",
        "mc_typst": "typ",
        "memory": "elf ko",
        "playlist_play": "m3u m3u8 pls",
        "precision_manufacturing": "gcode",
        "rss_feed": "rss",
        "settings": "dconf env jwmrc",
        "slideshow": "fodp",
        "storage": "img iso",
        "subtitles": "lrc ssa sub",
        "table_chart": "fods",
        "terminal": "awk cast csh terminal",
        "text_snippet": "info log nfo",
        "translate": "mo po strings xcstrings",
        "verified_user": "sig signature",
        "video_file": "3gp m4v",
        "view_in_ar": "scad",
    }.items():
        ext_aliases.update(dict.fromkeys(names.split(), symbol))

    # R2 将文件名和扩展名分表匹配。旧版没有该文件，仍沿用内置映射。
    rules = bundle / "yazi.tsv"
    if rules.is_file():
        targets = {"files": files, "exts": ext_aliases}
        for row in rows(rules):
            if row["type"] in targets and row["name"] in glyphs:
                targets[row["type"]][row["key"].lower()] = row["name"]

    # 同一模板中共享字形的别名使用同一个语义映射，例如 cpp、cc、cxx。
    by_icon = {
        0xE615: "settings", 0xE6B4: "mc_prettier", 0xE8D9: "mc_vite", 0xE655: "mc_eslint",
        0xF0868: "mc_container", 0xF1106: "mc_nuxt", 0xE660: "mc_gradle", 0xE702: "mc_branch",
        0xE62B: "mc_vim", 0xE71E: "mc_npm", 0xE60A: "license", 0xF0EEB: "architecture",
        0xE61D: "mc_cpp", 0xF336: "mc_freecad", 0xF001: "music_note", 0xF410: "archive",
        0xF499: "science", 0xF0565: "fingerprint", 0xE606: "mc_py", 0xF01A7: "view_in_ar",
        0xF019: "download", 0xE60B: "data_object", 0xE706: "mc_database",
    }

    def extension(ext):
        mime = mimetypes.types_map.get("." + ext, "").replace("/", "-")
        return glyphs.get(exts.get(ext, "mc_" + ext)) or icons.get(mime)

    section = group = ""
    result = []
    for line in template.splitlines(keepends=True):
        header = re.match(r'^\s*\[([^]]+)\]', line)
        if header:
            section = header[1]
            group = ""
        if section == "icon":
            start = re.match(r'^\s*(\w+)\s*=\s*\[', line)
            if start:
                group = start[1]
            entry = re.search(r'(?:name|if)\s*=\s*"([^"]+)"\s*,\s*text\s*=\s*"([^"]*)"', line)
            if entry and entry[2] not in converted:
                key = entry[1].lower() if group != "dirs" else entry[1]
                char = None
                if group == "dirs":
                    char = icons.get("folder-" + dirs.get(key, key.lower()), glyphs["folder"])
                elif group == "conds":
                    char = glyphs.get(conds.get(key))
                elif group == "files":
                    char = glyphs.get(files.get(key))
                elif group == "exts":
                    char = glyphs.get(ext_aliases.get(key)) or extension(key)
                if not char and len(entry[2]) == 1:
                    char = glyphs.get(by_icon.get(ord(entry[2])))
                if not char and "." in key and group in ("files", "exts"):
                    char = extension(key.rsplit(".", 1)[1])
                if char:
                    line = line[:entry.start(2)] + char + line[entry.end(2):]
        result.append(line)
    return "".join(result)


if __name__ == "__main__":
    source = Path(sys.argv[1]).read_text()
    template = source.replace("{{{", "[fold-start]").replace("}}}", "[fold-end]")
    template = convert(template, Path.home() / ".local/share/warden-monetcraft/current")
    if len(sys.argv) > 2:
        # 先完成按行匹配的图标替换，再按 TOML 键合并显示样式。
        import tomllib
        import tomli_w

        styles = tomllib.loads(Path(sys.argv[2]).read_text())
        try:
            theme = tomllib.loads(template)
        except tomllib.TOMLDecodeError:
            # 社区模板可能改用渲染前无法解析的表达式，不能因此阻止 DMS 启动。
            print("Yazi 社区模板暂时无法合并样式，保留原模板。", file=sys.stderr)
        else:
            for section, values in styles.items():
                theme.setdefault(section, {}).update(values)
            template = tomli_w.dumps(theme)
    sys.stdout.write(template)
