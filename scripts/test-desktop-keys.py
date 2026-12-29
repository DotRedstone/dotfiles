"""在临时仓库运行快捷键 CLI，避免读取或覆盖用户桌面配置。"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent
MAIN = "home/dot/niri/config.kdl"
DMS = "home/dot/desktop-shells/dms-binds.kdl"
OLD = "home/dot/desktop-shells/clavis-binds.kdl"
INCLUDE = 'include "./dms/binds.kdl"\n'


def block(*keys):
    return "binds {\n" + "".join(f"    {key} {{ quit; }}\n" for key in keys) + "}\n"


class DesktopKeys(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def cli(self, *args, status=0, seed=1, entry=None):
        command = [Path(sys.executable).resolve(), "-B"]
        if entry:
            command += [entry]
        else:
            command += [SCRIPTS / "desktop_keys.py", "--root", self.root]
        result = subprocess.run([*command, *args], cwd=self.root, input="[templates]\n",
                                env=dict(os.environ, HOME=str(self.root), PYTHONHASHSEED=str(seed)),
                                capture_output=True, text=True, timeout=10)
        self.assertEqual(result.returncode, status, result.stdout + result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        return result

    def test_aliases_all_conflicts_and_lines(self):
        self.write(MAIN, block("Mod+Ctrl+Shift+A", "Mod3+Prior", "XF86AudioMute",
                              "Mod5+WheelScrollUp", "Win+Alt") + INCLUDE)
        self.write(DMS, block('"SHIFT+Control+wIN+a"', "ISO_Level5_Shift+Page_Up",
                             "XF86_AudioMute", "ISO_Level3_Shift+wheelscrollup", "Alt+Super"))
        result = self.cli("--markdown", status=1)
        self.assertEqual(result.stdout, "")
        self.assertEqual(result.stderr.count("快捷键冲突"), 5)
        for line in range(2, 7):
            self.assertIn(f"{MAIN}:{line} ", result.stderr)
            self.assertIn(f"{DMS}:{line} ", result.stderr)
        self.assertIn("SHIFT+Control+wIN+a", result.stderr)

    def test_xkb_short_names_and_hidden_title(self):
        self.write(MAIN, block("AudioMute", "ScrollUp", "WheelScrollUp", "Mod+0x61") + INCLUDE)
        self.write(DMS, block("XF86AudioMute", "XF86ScrollUp", "Super+A"))
        result = self.cli(status=1)
        self.assertEqual(result.stderr.count("快捷键冲突"), 3)
        self.assertNotIn("WheelScrollUp", result.stderr)
        self.write(MAIN, 'binds { F1 hotkey-overlay-title="null" { quit; }; }')
        self.assertIn("| null | — |", self.cli("--markdown").stdout)

    def test_no_false_matches(self):
        self.write(MAIN, block("Mod+Return", "Mod+KP_Enter", "Ctrl+Return", "Return",
                               "Mod+Minus", "Mod+KP_Subtract", "Super_L", "Super_R",
                               "Mod+WheelScrollUp", "Mod+TouchpadScrollUp", "Mod+MouseLeft",
                               "Mod+Shift+1", "Mod+1", "F11", "XF86PowerOff"))
        self.assertIn("15 个", self.cli().stdout)

    def test_comments_strings_and_reproducibility(self):
        self.write(MAIN, r'''// binds { Mod+X { quit; }; }
/* { /* 多层 */ Mod+X { quit; } } */
/- binds { Mod+X { quit; }; }
other { binds { Mod+X { quit; }; }; }
shader r#"{
    binds { Mod+X { quit; }; }
}"#
binds /* { */ {
    /- Mod+X { quit; }
    "Mod+X" /- hotkey-overlay-title="忽略" repeat=false \
        hotkey-overlay-title="示例 | { \"//\" }" { spawn "https://example.org"; }
    Mod+Y hotkey-overlay-title=null { spawn-sh r#"echo "/* } */" | cat"#; }; Mod+Z { quit; }
}
''')
        result = self.cli("--markdown")
        self.assertEqual(result.stdout, self.cli("--markdown", seed=97).stdout)
        self.assertNotIn(str(self.root), result.stdout)
        self.assertIn("示例 &#124;", result.stdout)
        self.assertNotIn("忽略", result.stdout)
        self.assertIn("| 面板隐藏 |", result.stdout)
        self.assertIn("config.kdl:10]", result.stdout)
        self.assertEqual(result.stdout.count("config.kdl:12]"), 2)
        self.assertEqual(result.stdout.count("| `Mod+"), 3)

    def test_layouts_do_not_mix(self):
        self.write(MAIN, block("Mod+K") + INCLUDE)
        self.write(DMS, block("Mod+X"))
        self.write(OLD, block("Mod+X", "Super+K"))
        current = self.cli("--markdown").stdout
        self.assertIn(DMS, current)
        self.assertNotIn(OLD, current)
        legacy = self.cli("--layout", "clavis", status=1).stderr
        self.assertIn(OLD, legacy)
        self.assertNotIn(DMS, legacy)
        self.write(OLD, block("Mod+X"))
        self.assertIn("Clavis 旧样本", self.cli("--layout", "clavis", "--markdown").stdout)

    def test_only_reachable_includes(self):
        self.write(MAIN, block("Mod+K") + "// " + INCLUDE + "/- " + INCLUDE
                   + 'include "absent.kdl" optional=true\ninclude "noctalia.kdl"\n')
        self.write(DMS, block("Mod+K"))
        result = self.cli()
        self.assertIn("1 个", result.stdout)
        self.assertIn("可选文件", result.stderr)
        self.assertIn("生成文件", result.stderr)
        self.write("home/dot/niri/noctalia.kdl", block("Super+K"))
        self.assertIn("noctalia.kdl:2", self.cli(status=1).stderr)

    def test_nested_and_repeated_includes(self):
        self.write(MAIN, block("Mod+K") + 'include "parts/entry.kdl"\n')
        self.write("home/dot/niri/parts/entry.kdl", 'include "../dms/binds.kdl"\n')
        self.write(DMS, 'include "extra.kdl" optional=true\n' + block("Mod+J"))
        self.write("home/dot/niri/dms/extra.kdl", block("Win+K"))
        self.assertIn("extra.kdl:2", self.cli(status=1).stderr)
        self.write(MAIN, INCLUDE * 2)
        errors = self.cli(status=1).stderr
        self.assertEqual(errors.count(DMS + ":3"), 2)
        self.assertIn(f"引入于 {MAIN}:1", errors)
        self.assertIn(f"引入于 {MAIN}:2", errors)

    def test_explicit_mod_and_duplicate_in_same_file(self):
        self.write(MAIN, block("Mod+Q", "Super+Q") + 'input { mod-key "Alt"; }\n')
        self.assertIn("2 个", self.cli().stdout)
        self.write(MAIN, block("Mod+Q", "Alt+Q") + 'input { mod-key "Alt"; }\n')
        self.assertIn(f"{MAIN}:3", self.cli(status=1).stderr)

    def test_incomplete_is_not_success(self):
        for bad, message in [
            ('include "missing.kdl"', "缺少必需文件"),
            ('include "config.kdl"', "循环"),
            ('include "../*.kdl"', "无法可靠解析"),
            ('include "../../../../outside.kdl" optional=true', "超出仓库"),
            ('include "file" optional=maybe', "无法可靠解析"),
            ('include "file" optional="true"', "无法可靠解析"),
            ('binds { Mod+X { quit; }', "未闭合"),
            ('binds { Mod+X; }', "动作"),
            ('binds { Mod+X bad { quit; }; }', "属性"),
            ('/* unclosed', "注释"),
            ('"unterminated', "字符串"),
            (block("Bogus+X"), "修饰键"),
            (block("Mod+DefinitelyNotAKey"), "键名"),
            (block("Mod++K"), "修饰键"),
            (block('""'), "修饰键"),
        ]:
            with self.subTest(bad=bad):
                self.write(MAIN, block("Mod+J") + bad)
                result = self.cli("--markdown", status=2)
                self.assertIn(message, result.stderr)
                self.assertIn(MAIN + ":", result.stderr)
                self.assertEqual(result.stdout, "")
        self.write(MAIN, "// " + INCLUDE)
        self.assertIn("未找到有效快捷键", self.cli(status=2).stderr)

    def test_ci_entry_and_template_handoff(self):
        scripts = self.root / "scripts"
        scripts.mkdir()
        for script in ("check-desktop.py", "desktop_keys.py"):
            shutil.copy(SCRIPTS / script, scripts)
        entry = scripts / "check-desktop.py"
        self.write(MAIN, block("Mod+X") + INCLUDE)
        self.write(DMS, block("Super+X"))
        self.assertIn("快捷键冲突", self.cli(entry=entry, status=1).stderr)
        self.write(DMS, block("Super+Z"))
        result = self.cli(entry=entry, status=1)
        self.assertIn("Niri + DMS 共 2 个", result.stdout)
        self.assertIn("Matugen 未加载用户模板", result.stderr)
        self.write(MAIN, block("Mod+X"))
        self.assertIn(DMS, self.cli(entry=entry, status=1).stderr)


if __name__ == "__main__":
    unittest.main()
