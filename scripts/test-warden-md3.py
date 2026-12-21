"""在临时目录测试 Warden 的 DMS 配置片段。"""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "home/dot/desktop-shells/warden/profile.py"


class WardenProfile(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.config = Path(tmp.name)
        self.settings = self.config / "dms/settings.json"
        self.active = self.config / "dms/config.d/90-warden-md3.json"
        self.disabled = self.active.with_suffix(".json.disabled")

    def command(self, action, success=True):
        result = subprocess.run(
            [sys.executable, SCRIPT, action], text=True, capture_output=True,
            env=dict(os.environ, XDG_CONFIG_HOME=str(self.config)),
        )
        self.assertEqual(result.returncode == 0, success, result.stderr)
        return result.stdout

    def test_dynamic_layout(self):
        self.command("init")
        profile = json.loads(self.active.read_text())
        self.assertFalse(self.settings.exists())
        self.assertTrue(profile["wardenUiEnabled"])
        self.assertEqual(profile["wardenSelectionRole"], "primary")
        self.assertTrue(profile["wardenStrongLabels"])
        self.assertEqual(profile["wardenIslandOpacity"], 100)
        self.assertEqual(profile["interfaceStyle"], "expressive")
        # 布局不接管已有的壁纸、主题选择及 Matugen 开关。
        self.assertNotIn("currentThemeName", profile)
        self.assertNotIn("matugenSeedColor", profile)
        self.assertNotRegex(self.active.read_text(), r"#[0-9a-fA-F]{6}")
        for key in ("runDmsMatugenTemplates", "runUserMatugenTemplates", "generateThemeAtStartup"):
            self.assertNotIn(key, profile)
        for key in ("matugenScheme", "matugenSourceMode", "isLightMode", "wallpaperPath"):
            self.assertNotIn(key, profile)
        bar, = profile["barConfigs"]
        self.assertFalse(bar["wardenIslands"])
        self.assertFalse(bar["noBackground"])
        self.assertEqual(bar["widgetTransparency"], 0)
        self.assertTrue(profile["dashOptions"]["media"]["albumArtAccent"])
        self.assertEqual(bar["transparency"], 0)
        for key in ("leftWidgets", "centerWidgets", "rightWidgets"):
            self.assertTrue(bar[key])
        tiles = profile["controlCenterWidgets"]
        self.assertEqual(sum(bool(tile.get("wardenTile")) for tile in tiles), 4)
        self.assertEqual(next(t["w"] for t in tiles if t["id"] == "wardenMedia"),
                         profile["controlCenterColumns"])
        self.assertIn("edit", [tile["id"] for tile in tiles])

    def test_existing_settings(self):
        self.active.parent.mkdir(parents=True)
        self.settings.write_text('{"barConfigs":[],"matugenScheme":"scheme-vibrant"}')
        other = self.active.parent / "10-screens.json"
        side = {"id": "side", "position": 1, "enabled": True}
        plugin = {"id": "plugin_example", "enabled": True, "custom": 7}
        top = {"id": "main", "screenPreferences": ["panel"], "autoHide": True,
               "leftWidgets": [plugin, {"id": "clock", "custom": True}]}
        old = {"dashOptions": {"media": {"lyrics": False}},
               "barConfigs": [side, top], "controlCenterWidgets": [dict(plugin, row=1, col=2)]}
        other.write_text(json.dumps(old))
        self.command("init")
        profile = json.loads(self.active.read_text())
        self.assertEqual(json.loads(other.read_text()), old)
        self.assertEqual(json.loads(self.settings.read_text())["barConfigs"], [])
        self.assertEqual(profile["barConfigs"][0], side)
        self.assertFalse(profile["dashOptions"]["media"]["lyrics"])
        bar = profile["barConfigs"][1]
        for key in ("screenPreferences", "id", "autoHide"):
            self.assertEqual(bar[key], top[key])
        self.assertIn(plugin, bar["leftWidgets"])
        self.assertTrue(next(w for w in bar["centerWidgets"] if w["id"] == "clock")["custom"])
        self.assertIn(plugin, profile["controlCenterWidgets"])

    def test_local_edits_and_reversal(self):
        self.command("init")
        edited = self.active.read_text().replace('"spacing": 8', '"spacing": 11')
        self.active.write_text(edited)
        self.command("init")
        self.command("off")
        self.command("init")
        self.assertFalse(self.active.exists())
        self.assertTrue(self.command("status").startswith("off"))
        self.command("on")
        self.assertEqual(self.active.read_text(), edited)
        self.assertFalse(self.disabled.exists())

    def test_opt_out_before_first_start(self):
        self.command("off")
        self.command("init")
        self.assertFalse(self.active.exists())
        self.assertTrue(self.disabled.is_file())

    def test_style_without_top_bar(self):
        self.settings.parent.mkdir()
        original = '{"barConfigs":[{"island":true},{"dot":true},{"position":1}]}'
        self.settings.write_text(original)
        self.command("init")
        profile = json.loads(self.active.read_text())
        self.assertTrue(profile["wardenUiEnabled"])
        self.assertNotIn("barConfigs", profile)
        self.assertNotIn("frameEnabled", profile)
        self.assertEqual(self.settings.read_text(), original)

    def test_unusable_config(self):
        self.settings.parent.mkdir()
        for data in ("{", '{"barConfigs":null}'):
            self.settings.write_text(data)
            self.command("init", success=False)
            self.assertEqual(self.settings.read_text(), data)
            self.assertFalse(self.active.exists())


if __name__ == "__main__":
    unittest.main()
