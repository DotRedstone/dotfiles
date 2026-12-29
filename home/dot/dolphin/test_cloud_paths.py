"""用未挂载的合成主目录验证三个文件工具的掉挂保护。"""

import os
import shutil
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

from PyQt6.QtGui import QImage
from PyQt6.QtWidgets import QApplication

from archives import extract_gbk
from cloud_paths import CLOUD_ROOTS
from media import convert
from pdf import merge


class CloudPathsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication([])

    def setUp(self):
        work = Path(__file__).resolve().parent / "work"
        work.mkdir(exist_ok=True)
        temp = tempfile.TemporaryDirectory(dir=work)
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.enterContext(patch.dict(os.environ, HOME=temp.name))

    def samples(self, folder):
        folder.mkdir(parents=True, exist_ok=True)
        archive = folder / "合成.zip"
        with zipfile.ZipFile(archive, "w") as out:
            out.writestr("内容.txt", b"ok")
        image = QImage(64, 64, QImage.Format.Format_RGB32)
        image.fill(0xff2288)
        paths = [folder / f"图片 {i}.png" for i in (1, 2)]
        for path in paths:
            self.assertTrue(image.save(str(path)))
        return archive, [path.as_uri() for path in paths]

    def test_offline(self):
        self.assertEqual(len(CLOUD_ROOTS - {"Cloud"}), 6)
        for root in sorted(CLOUD_ROOTS):
            for folder in (self.home / root, self.home / root / "子目录"):
                with self.subTest(folder=folder):
                    archive, images = self.samples(folder)
                    before = set(folder.iterdir())
                    # 在打开文件或创建临时输出前拒绝，URL 输入也须检查。
                    with patch.object(os, "open", side_effect=AssertionError):
                        with self.assertRaises(extract_gbk.Refused):
                            extract_gbk.extract(archive)
                        with self.assertRaises(ValueError):
                            convert.convert("ffmpeg", "webp", images[0], self.fail)
                        with self.assertRaises(ValueError):
                            merge.combine("images", images, self.fail)
                    self.assertEqual(before, set(folder.iterdir()))

    def test_archive_destination(self):
        for root in CLOUD_ROOTS:
            with self.subTest(root=root), self.assertRaises(extract_gbk.Refused):
                extract_gbk.extract(self.home / (root + ".zip"))

    def test_local(self):
        for name in ("Local/Documents", "Documents-old", "Share2"):
            with self.subTest(name=name):
                folder = self.home / name
                archive, images = self.samples(folder)
                extract_gbk.extract(archive)
                self.assertEqual((folder / "合成/内容.txt").read_bytes(), b"ok")
                convert.convert(shutil.which("ffmpeg"), "webp", images[0], lambda *_: None)
                self.assertTrue((folder / "图片 1-converted.webp").is_file())
                output = merge.combine("images", images, lambda *_: True)
                self.assertEqual(output, folder / "图片合集.pdf")
                self.assertTrue(output.is_file())


if __name__ == "__main__":
    unittest.main()
