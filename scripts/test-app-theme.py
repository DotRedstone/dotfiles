"""用合成 CSS 与 TOML 检查应用配色边界。依赖 tinycss2、tomlkit。"""

import json
from pathlib import Path
import runpy
import tempfile
import tomllib
import unittest

import tinycss2 as css

HOME_MODULES = Path(__file__).resolve().parents[1] / "home/dot"
sync = runpy.run_path(HOME_MODULES / "codex/sync-theme.py")["sync"]
scoped = runpy.run_path(HOME_MODULES / "zen-browser/scope-content.py")["scoped"]


class ThemeTest(unittest.TestCase):
    def test_web_scope(self):
        source = """
        @media (prefers-color-scheme: dark) {
          * { --base: #123456; --text: #ddeeff; --primary: var(--site); }
        }
        @media (prefers-color-scheme: light) { * { --base: #fffabc; } }
        @-moz-document url("about:home") { .tile { color: var(--text); } }
        @-moz-document url-prefix("https://example.org") { img { filter: invert(1); } }
        ::selection, .external-link { color: var(--primary) !important; }
        """
        rules = css.parse_stylesheet("\n".join(scoped(source)), skip_whitespace=True)
        self.assertEqual([rule.lower_at_keyword for rule in rules],
                         ["-moz-document", "media", "-moz-document", "-moz-document", "-moz-document"])
        web = rules[1].serialize()
        self.assertIn('[data-darkreader-mode="dynamic"][data-darkreader-scheme="dark"]', web)
        self.assertIn("--wd-start-base: #123456", web)
        self.assertNotIn("--site", web)
        self.assertIn('url("about:home")', rules[3].serialize())
        self.assertIn("::selection", rules[-1].serialize())

    def test_custom_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            config = home / ".codex/config.toml"
            config.parent.mkdir()
            config.write_text("""[desktop]
appearance = "system"
[desktop.appearanceDarkChromeTheme]
accentSource = "custom"
opaqueWindows = false
contrast = 81
fonts = {ui = "Inter"}
semanticColors = {extra = "#334455"}
[desktop.appearanceLightChromeTheme]
accentSource = "system"
""")
            path = home / ".cache/dms/codex-palettes.json"
            path.parent.mkdir(parents=True)
            palette = dict(accent="#111111", ink="#eeeeee", surface="#222222",
                           semanticColors=dict(diffAdded="#113311", diffRemoved="#ff2222", skill="#bbbbbb"))
            path.write_text(json.dumps({f"appearance{mode}ChromeTheme": dict(palette, contrast=60)
                                        for mode in ("Light", "Dark")}))
            expected = tomllib.loads(config.read_text())
            dark = expected["desktop"]["appearanceDarkChromeTheme"]
            dark.update(palette, semanticColors=dict(dark["semanticColors"], **palette["semanticColors"]))
            sync(home)
            result = config.read_text()
            self.assertEqual(tomllib.loads(result), expected)
            sync(home)
            self.assertEqual(config.read_text(), result)
            config.write_text("[desktop]\n")
            sync(home)
            self.assertEqual(config.read_text(), "[desktop]\n")


if __name__ == "__main__":
    unittest.main()
