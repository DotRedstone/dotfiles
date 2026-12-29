"""用临时打包定义与合成补丁验证审计输出、只读边界和退出码。"""

import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).with_name("audit-dms-patches.py").resolve()
CHANGE = "--- a/X.qml\n+++ b/X.qml\n@@ -1 +1 @@\n-old\n+new\n"


class AuditTest(unittest.TestCase):
    def run_audit(self, package, *args, **patches):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            files = {"dms-package.nix": package, **patches}
            for name, text in files.items():
                (root / name).parent.mkdir(parents=True, exist_ok=True)
                (root / name).write_text(text, encoding="utf-8")
            result = subprocess.run(
                [sys.executable, "-IB", SCRIPT, "dms-package.nix", *args], cwd=root,
                capture_output=True, encoding="utf-8", check=False,
            )
            self.assertEqual({str(p.relative_to(root)): p.read_text(encoding="utf-8")
                              for p in root.rglob("*") if p.is_file()}, files)
            return result

    def test_order_and_layers(self):
        result = self.run_audit("""
            patch --batch -p1 < ${./go.patch}
            apply_ui_patch() {
                patch --batch -p1 < "$1"
            }
            # apply_ui_patch ${./unused.patch}
            apply_ui_patch ${./z.patch}
            ${lib.optionalString enableLake ''
              apply_ui_patch ${./lake.patch}
            ''}
            apply_ui_patch ${./a.patch} # 后续无条件调用
        """, **{
            "go.patch": CHANGE, "z.patch": CHANGE * 2,
            "lake.patch": CHANGE.replace("a/X.qml", "/dev/null"),
            "a.patch": CHANGE.replace("b/X.qml", "/dev/null"),
        })
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("03 UI lake.patch [可选壁纸 enableLake]", result.stdout)
        self.assertEqual(result.stdout.count("可选壁纸"), 1)
        self.assertIn("4 次接入，2 个目标，1 个跨补丁目标", result.stdout)
        self.assertIn("UI X.qml  z.patch → lake.patch → a.patch", result.stdout)
        self.assertIn("未验证补丁能否应用", result.stdout)

    def test_ui_prerequisite(self):
        # 三份补丁即使修改同一目标，也只约束已验证的 shell → tile。
        patches = {f"warden/{name}.patch": CHANGE for name in ("shell", "controls/tile", "controls/focus")}
        shell, tile, focus = [f"apply_ui_patch ${{./{name}}}\n" for name in patches]
        for package in (shell + tile + focus, focus + shell + tile):
            self.assertEqual(self.run_audit(package, **patches).returncode, 0)
        for package in (tile + shell, tile, "${lib.optionalString enableLake ''\n" + shell + "''}\n" + tile):
            with self.subTest(package=package):
                result = self.run_audit(package, **patches)
                self.assertEqual(result.returncode, 1)
                self.assertIn("先接入 warden/shell.patch", result.stderr)

    def test_distinct_conditions(self):
        result = self.run_audit("""
            ${lib.optionalString enableLake ''
              apply_ui_patch ${./warden/shell.patch}
            ''}
            ${lib.optionalString enableSearch ''
              apply_ui_patch ${./warden/controls/tile.patch}
            ''}
        """, **{"warden/shell.patch": CHANGE, "warden/controls/tile.patch": CHANGE})
        self.assertEqual(result.returncode, 1)
        self.assertIn("可选检索 enableSearch", result.stdout)
        self.assertIn("先接入 warden/shell.patch", result.stderr)

    def test_replay_combinations(self):
        package = """\
            patch --batch -p1 < ${./go.patch}
            apply_ui_patch ${./start.patch}
            ${lib.optionalString enableLake ''
              apply_ui_patch ${./warden/wallpaper/guard.patch}
            ''}
            ${lib.optionalString enableSearch ''
              apply_ui_patch ${./warden/search/file-actions.patch}
            ''}
            """
        patches = {
            "go.patch": CHANGE, "core/X.qml": "old\n",
            "start.patch": CHANGE, "ui/X.qml": "old\n", "ui/Y.qml": "old\n",
            "warden/wallpaper/guard.patch": CHANGE.replace("X.qml", "Y.qml"),
            "warden/search/file-actions.patch": CHANGE.replace("-old\n+new", "-new\n+last"),
        }
        args = ("--ui-base", "ui", "--core-base", "core")
        result = self.run_audit(package, *args, **patches)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("Go 顺向零模糊重放通过", result.stdout)
        for lake, search in [(0, 0), (0, 1), (1, 0), (1, 1)]:
            self.assertIn(f"UI enableLake={lake} enableSearch={search} 顺向零模糊重放通过，"
                          f"{1 + lake + search} 份补丁", result.stdout)

        patches["warden/search/file-actions.patch"] = CHANGE.replace("-old\n+new", "-missing\n+last")
        result = self.run_audit(package, *args, **patches)
        self.assertEqual(result.returncode, 1)
        for lake in (0, 1):
            self.assertIn(f"UI enableLake={lake} enableSearch=0 顺向零模糊重放通过", result.stdout)
            self.assertIn(f"UI enableLake={lake} enableSearch=1 第 7 行 warden/search/file-actions.patch",
                          result.stderr)
        self.assertEqual(result.stderr.count("patching file X.qml"), 2)
        self.assertEqual(result.stderr.count("Hunk #1 FAILED"), 2)

    def test_missing_core_still_checks_ui(self):
        result = self.run_audit("patch -p1 < ${./go.patch}\napply_ui_patch ${./ui.patch}",
                                "--core-base", "missing", "--ui-base", "ui",
                                **{"go.patch": CHANGE, "ui.patch": CHANGE, "ui/X.qml": "old\n"})
        self.assertEqual(result.returncode, 1)
        self.assertIn("Go 未找到补丁或基础目录", result.stderr)
        self.assertIn("UI 顺向零模糊重放通过", result.stdout)

    def test_offset_is_reported(self):
        result = self.run_audit("apply_ui_patch ${./test.patch}", "--ui-base", "ui",
                                **{"test.patch": CHANGE, "ui/X.qml": "extra\nold\n"})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("test.patch 存在行偏移", result.stderr)

    def test_replay_rejects_reverse_fuzz_and_escape(self):
        context = CHANGE.replace("-1 +1", "-1,3 +1,3").replace("-old", " first\n-old") + " last\n"
        for original, patch in [("new\n", CHANGE), ("drift\nold\nlast\n", context),
                                ("old\n", CHANGE.replace("X.qml", "../X.qml"))]:
            with self.subTest(original=original):
                result = self.run_audit("apply_ui_patch ${./test.patch}", "--ui-base", "ui",
                                        **{"test.patch": patch, "ui/X.qml": original})
                self.assertEqual(result.returncode, 1)
                self.assertIn("test.patch", result.stderr)

    def test_errors(self):
        for definition, reason in [
            ("${lib.optionalString enableLake ''\n${lib.optionalString enableSearch ''\n''}\n''}", "嵌套"),
            ("${lib.optionalString other ''\napply_ui_patch ${./ok.patch}\n''}", "未知"),
            ("${lib.optionalString (enableLake && enableSearch) ''\n''}", "不支持"),
            ("apply_ui_patch ${./warden/wallpaper/guard.patch}", "需要 enableLake"),
            ("{ enableSearch ? false }:\napply_ui_patch ${./ok.patch}", "enableSearch 缺少"),
            ("# 无补丁", "未找到补丁调用"),
            ("apply_ui_patch ${./missing.patch}", "missing.patch 缺失"),
            ("apply_ui_patch ${./bad.patch}", "无有效统一差异文件头"),
            ("apply_ui_patch ${variable}", "无法识别"),
            ("apply_ui_patch ${./../outside.patch}", "无法识别"),
            ("apply_ui_patch ${./ok.patch}\n" * 2, "重复接入"),
            ("${lib.optionalString enableLake ''\napply_ui_patch ${./ok.patch}", "未闭合"),
        ]:
            with self.subTest(definition=definition):
                result = self.run_audit(definition, **{"ok.patch": CHANGE, "bad.patch": "+++ b/X.qml\n"})
                self.assertEqual(result.returncode, 1)
                self.assertIn(reason, result.stderr)


if __name__ == "__main__":
    unittest.main()
