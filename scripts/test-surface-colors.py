"""用合成色板和指定的 Niri 校验窗口底色规则，不连接桌面会话。"""

import argparse
import json
from pathlib import Path
import runpy
import subprocess
import tempfile


HOME_MODULES = Path(__file__).resolve().parents[1] / "home/dot"
generator = runpy.run_path(str(HOME_MODULES / "theme/surface-colors.py"))


def check(niri, legacy, flat_only):
    profiles = json.loads(subprocess.check_output([
        "nix-instantiate", "--eval", "--strict", "--json", "--expr",
        "(import ./qq/theme.nix).warden.surfaceColors // "
        "(import ./wechat/theme.nix).warden.surfaceColors",
    ], cwd=HOME_MODULES))
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "rules.kdl"
        for mode, count in (("dark", 5), ("light", 3), ("dark", 5)):
            # 第一版平坦检测能加载没有区域属性的浅色规则。
            fallback = legacy or (flat_only and mode == "dark")
            roles = generator["SHADES"][mode].values()
            colors = {key: "#615272" for pair in roles for key in pair[:2]}
            colors["surface_container_high"] = "#303138"
            palette = {"mode": mode, "colors": {mode: colors}}
            generator["update"](palette, profiles, path, niri)
            text = path.read_text()
            assert text.split("\n", 1)[1] == generator["render"](palette, profiles, legacy=fallback)
            dark = mode == "dark"
            assert text.count("surface-color-flat true") == (0 if fallback else 1 + int(dark))
            wechat_count = 9 if dark and not fallback else 0
            assert text.count('surface-color "') == (0 if fallback else count) + wechat_count
            assert ('match app-id="^QQ$"' in text) == (not fallback)
            assert ('match app-id="^wechat$"' in text) == (dark and not fallback)
            if fallback or not dark:
                assert "region=" not in text
            else:
                assert text.count('region="top"') == 1
                assert '"#595959" "#303138" region="top"' in text
                assert text.count('region="side"') == 5
                assert '"#2f2f30"' in text and 'region="side"' in text.split('"#2f2f30"')[1].splitlines()[0]
                assert text.count('region="content"') == 3
                assert 'region="exact"' not in text
            subprocess.run([niri, "validate", "-c", path], check=True)

        # 单独停用 QQ 后清除旧规则，不影响微信。
        generator["update"](palette, {"wechat": profiles["wechat"]}, path, niri)
        text = path.read_text()
        assert "QQ" not in text
        assert text.count('surface-color "') == (0 if legacy or flat_only else 9)
        assert text.count('region="content"') == (0 if legacy or flat_only else 3)

        # 单独停用公众号区域后仍需保护列表同色的气泡。
        chat = profiles["wechat"].copy()
        chat["dark"] = {k: v for k, v in chat["dark"].items() if chat["regions"].get(k) != "content"}
        chat["regions"] = {k: v for k, v in chat["regions"].items() if v != "content"}
        generator["update"](palette, {"wechat": chat}, path, niri)
        text = path.read_text()
        assert text.count('region="side"') == (0 if fallback else 3)
        assert text.count('surface-color "') == (0 if fallback else 6)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("niri", help="待验证的 Niri 可执行文件")
    versions = parser.add_mutually_exclusive_group()
    versions.add_argument("--legacy", action="store_true", help="验证只支持逐色替换的旧补丁")
    versions.add_argument("--flat-only", action="store_true", help="验证不支持区域属性的平坦检测")
    args = parser.parse_args()
    check(args.niri, args.legacy, args.flat_only)
