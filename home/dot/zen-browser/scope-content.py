"""约束社区模板的页面范围，给 Dark Reader 单独提供启动色板。"""

from pathlib import Path
import re
import sys

import tinycss2 as css


INTERNAL = ('url-prefix("about:"), url-prefix("chrome://browser/"), '
            'url-prefix("chrome://mozapps/content/preferences/")')
VARIABLES = {"--base", "--overlay", "--text", "--primary"}


def scoped(source):
    # 已有的文档规则保留原边界，避免嵌套 @-moz-document。
    for rule in css.parse_stylesheet(source, skip_whitespace=True, skip_comments=True):
        name = getattr(rule, "lower_at_keyword", None)
        if name == "-moz-document":
            targets = css.serialize(rule.prelude).strip()
            if re.fullmatch(r'(?:url(?:-prefix)?\("(?:about:|chrome://)[^"]*"\)\s*,?\s*)+', targets):
                yield rule.serialize()
        elif rule.type == "qualified-rule" or name == "media":
            yield f"@-moz-document {INTERNAL} {{\n{rule.serialize()}\n}}"
            if name == "media" and css.serialize(rule.prelude).strip() == "(prefers-color-scheme: dark)":
                yield from reader_palette(rule.content)


def reader_palette(content):
    # 只复制纯色，避免网站自己的 --primary 等变量干扰启动色板。
    for rule in css.parse_blocks_contents(content, skip_whitespace=True, skip_comments=True):
        if rule.type != "qualified-rule" or css.serialize(rule.prelude).strip() != "*":
            continue
        colors = []
        for prop in css.parse_blocks_contents(rule.content, skip_whitespace=True, skip_comments=True):
            if prop.type == "declaration" and prop.name in VARIABLES:
                value = css.serialize(prop.value).strip()
                if re.fullmatch(r"#[0-9a-fA-F]{6}", value):
                    colors.append(f"  --wd-start-{prop.name[2:]}: {value} !important;")
        if colors:
            yield ('@media (prefers-color-scheme: dark) and (forced-colors: none) {\n'
                   ':root[data-darkreader-mode="dynamic"][data-darkreader-scheme="dark"] {\n'
                   + "\n".join(colors) + "\n}\n}")


if __name__ == "__main__":
    for block in scoped(Path(sys.argv[1]).read_text()):
        print(block)
