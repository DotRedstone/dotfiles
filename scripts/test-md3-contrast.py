"""只用合成色板验证 MD3E 对比度和命令行报告。"""

import json
import runpy
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().with_name("check-md3-contrast.py")
CHECKER = runpy.run_path(str(SCRIPT))


def branch(ink, paper):
    # 独立列出测试色板，防止检查器漏掉角色时测试数据也同步缩减。
    colors = dict.fromkeys((
        "surface", "surface_dim", "surface_bright", "surface_variant",
        "surface_container_lowest", "surface_container_low", "surface_container",
        "surface_container_high", "surface_container_highest", "inverse_on_surface",
    ), paper)
    colors.update(dict.fromkeys(("on_surface", "on_surface_variant", "outline", "inverse_surface"), ink))
    for role in ("primary", "secondary", "tertiary", "error"):
        colors[role] = ink
        colors[f"on_{role}"] = paper
        colors[f"{role}_container"] = paper
        colors[f"on_{role}_container"] = ink
    return colors


def palette():
    return {"mode": "light", "colors": {
        "light": branch("#000000", "#fFfFfF"),
        "dark": branch("#FFFFFF", "#000000"),
    }}


def command(*args, raw=b""):
    return subprocess.run([sys.executable, "-IB", SCRIPT, *args], input=raw, capture_output=True, check=False)


class ContrastTest(unittest.TestCase):
    def check_json(self, data, expected):
        result = command("--json", "-", raw=json.dumps(data).encode())
        self.assertEqual(result.stderr, b"")
        self.assertEqual(result.returncode, expected)
        report = json.loads(result.stdout)
        self.assertEqual(report["exit_code"], expected)
        return report

    def test_luminance(self):
        luminance = CHECKER["luminance"]
        for rgb, expected in (("#ff0000", 0.2126), ("#00ff00", 0.7152), ("#0000ff", 0.0722),
                              ("#0a0a0a", 0.003035269835), ("#0b0b0b", 0.003346535764),
                              ("#808080", 0.215860500114)):
            self.assertAlmostEqual(luminance(rgb), expected, places=11)

    def test_exact_minimum_passes(self):
        for threshold in (3.0, 4.5):
            levels = {"ink": 0.075, "paper": threshold * 0.125 - 0.05}
            row = CHECKER["check_pair"]("light", levels, "ink", "paper", threshold)
            self.assertEqual(row["ratio"], threshold)
            self.assertEqual(row["status"], "pass")

    def test_both_modes(self):
        result = self.check_json(palette(), 0)
        self.assertEqual(result["errors"], [])
        self.assertEqual(result["summary"], {"pass": 58, "fail": 0, "skipped": 0})
        pairs = {(row["mode"], row["foreground"], row["background"]) for row in result["checks"]}
        self.assertEqual(len(pairs), 58)
        for mode in ("light", "dark"):
            for role in ("primary", "secondary", "tertiary", "error"):
                self.assertIn((mode, f"on_{role}", role), pairs)
                self.assertIn((mode, f"on_{role}_container", f"{role}_container"), pairs)
            self.assertIn((mode, "on_surface_variant", "surface_dim"), pairs)
            self.assertIn((mode, "on_surface", "surface_container_highest"), pairs)
        self.assertTrue(all(row["ratio"] == 21 for row in result["checks"]))

    def test_inactive_branch_can_fail_alone(self):
        data = palette()
        data["colors"]["dark"]["on_secondary_container"] = "#000000"
        result = self.check_json(data, 1)
        failed, = [row for row in result["checks"] if row["status"] == "fail"]
        self.assertEqual(failed, {
            "mode": "dark", "foreground": "on_secondary_container",
            "background": "secondary_container", "ratio": 1, "minimum": 4.5, "status": "fail",
        })

    def test_thresholds_before_rounding(self):
        # 每对样本按三位小数显示相同，实际分列阈值两侧。
        for role, minimum, below, above in (
            ("on_primary_container", 4.5, "#9b668b", "#966b77"),
            ("outline", 3.0, "#9a9398", "#9b957f"),
        ):
            for color, code in ((below, 1), (above, 0)):
                data = palette()
                data["colors"]["light"][role] = color
                result = self.check_json(data, code)
                row, = [r for r in result["checks"] if r["mode"] == "light" and r["foreground"] == role]
                self.assertEqual(row["minimum"], minimum)
                self.assertEqual(round(row["ratio"], 3), minimum)
                self.assertEqual(row["ratio"] < minimum, code == 1)

    def test_missing_and_invalid_do_not_hide_failures(self):
        data = palette()
        del data["colors"]["light"]["surface"]
        data["colors"]["dark"]["on_error"] = "#FFFFFF"
        data["colors"]["dark"]["outline"] = "not-a-color"
        result = self.check_json(data, 2)
        self.assertEqual(result["errors"], [
            {"path": "colors.light.surface", "code": "missing"},
            {"path": "colors.dark.outline", "code": "invalid_color"},
        ])
        self.assertEqual(result["summary"], {"pass": 51, "fail": 1, "skipped": 6})
        for row in result["checks"]:
            self.assertEqual(row["ratio"] is None, row["status"] == "skipped")

    def test_invalid_color_formats(self):
        for value in ("#abc", "FFFFFF", "#12345678", "#12345g", "#aaaaaa\n", None, 0, [], {}):
            with self.subTest(value=value):
                data = palette()
                data["colors"]["dark"]["primary"] = value
                result = self.check_json(data, 2)
                self.assertEqual(result["errors"], [{"path": "colors.dark.primary", "code": "invalid_color"}])

    def test_invalid_structure(self):
        for data, path, code in (([], "$", "expected_object"), ({}, "colors", "missing"),
                                 ({"colors": []}, "colors", "expected_object")):
            result = self.check_json(data, 2)
            self.assertEqual(result["errors"], [{"path": path, "code": code}])
            self.assertEqual(result["checks"], [])
        data = palette()
        del data["colors"]["light"]
        result = self.check_json(data, 2)
        self.assertEqual(result["errors"], [{"path": "colors.light", "code": "missing"}])
        self.assertEqual(result["summary"]["pass"], 29)
        data["colors"]["light"] = None
        self.assertEqual(self.check_json(data, 2)["errors"][0]["code"], "expected_object")

    def test_bad_input(self):
        for raw in (b"{", b"\xff", b'{"colors":NaN}'):
            result = command("--json", "-", raw=raw)
            self.assertEqual(result.returncode, 2)
            self.assertEqual(json.loads(result.stdout)["errors"][0]["code"], "invalid_json")
        self.assertEqual(command().returncode, 2)

    def test_file_and_text_output(self):
        with tempfile.TemporaryDirectory(dir=SCRIPT.parent) as tmp:
            path = Path(tmp) / "synthetic.json"
            result = command("--json", path)
            self.assertEqual(result.returncode, 2)
            self.assertEqual(json.loads(result.stdout)["errors"][0]["code"], "read_error")
            data = palette()
            data["colors"]["light"]["outline"] = "#ffffff"
            del data["colors"]["dark"]["on_primary"]
            raw = json.dumps(data).encode()
            path.write_bytes(raw)
            result = command(path)
            self.assertEqual(path.read_bytes(), raw)
            self.assertEqual(result.returncode, 2)
            self.assertIn(b"FAIL    light outline / surface  1.000000", result.stdout)
            self.assertIn(b"SKIPPED dark on_primary / primary", result.stdout)
            self.assertIn(b"colors.dark.on_primary missing", result.stderr)


if __name__ == "__main__":
    unittest.main()
