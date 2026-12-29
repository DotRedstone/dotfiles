"""在 work/ 中生成合成输入，使用 Qt 离屏平台运行。"""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from PyQt6.QtCore import QTimer
from PyQt6.QtGui import QImage, QPainter, QPdfWriter
from PyQt6.QtWidgets import QApplication, QListWidget

import merge


def yes(*args):
    return True


class MergeTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication([])

    def setUp(self):
        work = Path(__file__).resolve().parent / "work"
        work.mkdir(exist_ok=True)
        tmp = tempfile.TemporaryDirectory(dir=work)
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.files = [self.root / f"-第 '章' # {n}.pdf" for n in (10, 2, 1)]
        for path, n in zip(self.files, (10, 2, 1)):
            writer = QPdfWriter(str(path))
            painter = QPainter(writer)
            painter.drawText(200, 500, f"Page{n}")
            painter.end()
            del writer
        self.args = [p.as_uri() for p in self.files]

    def test_pdf(self):
        before = [p.read_bytes() for p in self.files]
        existing = self.root / "合并文档.pdf"
        existing.write_bytes(b"keep")
        target = merge.combine("pdf", self.args, yes)
        self.assertEqual(target.name, "合并文档 (2).pdf")
        self.assertEqual(existing.read_bytes(), b"keep")
        self.assertEqual(before, [p.read_bytes() for p in self.files])
        text = subprocess.check_output(["pdftotext", target, "-"])
        self.assertEqual(text.split(), [b"Page1", b"Page2", b"Page10"])

    def test_multipage_and_replaced_path(self):
        multi = merge.combine("pdf", self.args, yes)

        def replace(paths, target):
            self.files[0].unlink()
            self.files[0].symlink_to(self.files[1])
            return True

        target = merge.combine("pdf", [str(multi), self.args[0]], replace)
        text = subprocess.check_output(["pdftotext", target, "-"])
        self.assertEqual(text.split(), [b"Page10", b"Page1", b"Page2", b"Page10"])

    def test_images(self):
        args = []
        for n, suffix in [(10, ".png"), (2, ".JPEG"), (1, ".png")]:
            image = QImage(200 + n * 20, 300, QImage.Format.Format_RGB32)
            image.fill(0)
            path = self.root / f"插图 {n}{suffix}"
            self.assertTrue(image.save(str(path)))
            args.append(str(path))
        target = merge.combine("images", args, yes)
        info = subprocess.check_output(["pdfinfo", "-f", "1", "-l", "3", target])
        widths = [line.split()[3] for line in info.splitlines() if b" size:" in line
                  and line.startswith(b"Page ")]
        self.assertEqual(widths, [b"110", b"120", b"200"])

    def test_cancel(self):
        seen = []

        def cancel():
            window = self.app.activeModalWidget()
            order = window.findChild(QListWidget)
            seen.extend(order.item(i).text() for i in range(order.count()))
            window.reject()

        QTimer.singleShot(0, cancel)
        self.assertIsNone(merge.combine("pdf", self.args, merge.preview))
        self.assertEqual(len(seen), 3)
        for path, row in zip(reversed(self.files), seen):
            self.assertIn(path.name, row)
        self.assertCountEqual(self.root.iterdir(), self.files)

    def test_race(self):
        def race(paths, target):
            target.write_bytes(b"other")
            return True

        with self.assertRaisesRegex(ValueError, "同名"):
            merge.combine("pdf", self.args, race)
        self.assertEqual((self.root / "合并文档.pdf").read_bytes(), b"other")

    def test_invalid(self):
        for mode, suffix in [("images", ".png"), ("pdf", ".pdf")]:
            bad = self.root / ("错误" + suffix)
            bad.write_bytes(b"invalid")
            before = set(self.root.iterdir())
            with self.assertRaises(ValueError):
                merge.combine(mode, [str(bad)] * 2, yes)
            self.assertEqual(before, set(self.root.iterdir()))

    def test_nonlocal(self):
        with patch.object(merge.os, "open", side_effect=AssertionError):
            for arg in ["smb://example.invalid/a.pdf", "file://host/a.pdf",
                        str(Path.home() / "Cloud/a.pdf"), "../a.pdf", "/a.png"]:
                with self.assertRaises(ValueError):
                    merge.combine("pdf", [arg, self.args[0]], yes)
        for fs in ("nfs4", "cifs", "fuse.rclone", "autofs", "unknown"):
            mounts = dict.fromkeys(merge.mount_types(), fs)
            with patch.object(merge, "mount_types", return_value=mounts):
                with self.assertRaisesRegex(ValueError, "挂载"):
                    merge.combine("pdf", self.args, yes)

    def test_special(self):
        (self.root / "链接.pdf").symlink_to(self.files[0])
        (self.root / "目录.pdf").mkdir()
        (self.root / "别名").symlink_to(self.root)
        os.mkfifo(self.root / "管道.pdf")
        for name in ["链接.pdf", "目录.pdf", "管道.pdf", "别名/a.pdf"]:
            with self.assertRaises(ValueError):
                merge.combine("pdf", [str(self.root / name), self.args[0]], yes)


if __name__ == "__main__":
    unittest.main()
