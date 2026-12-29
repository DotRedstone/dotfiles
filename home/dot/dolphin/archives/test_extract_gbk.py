"""只在模块下的 work/ 中生成小型 ZIP，不启动桌面通知。"""

import errno
import os
import shutil
import stat
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import Mock, patch

import extract_gbk as gbk


class ExtractionTest(unittest.TestCase):
    def setUp(self):
        work = Path(__file__).resolve().parent / "work"
        work.mkdir(exist_ok=True)
        temp = tempfile.TemporaryDirectory(dir=work)
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.source = self.base / "- 测试 ' & $(test) %f.ZIP"
        self.dest = self.source.with_suffix("")

    def make(self, *names):
        with zipfile.ZipFile(self.source, "w") as archive:
            for name in names:
                archive.writestr(name, b"" if str(name).endswith("/") else b"sample")

    def replace(self, old, new):
        # 等长替换本地头和中央目录中的 ASCII 占位名，保留未置位的 UTF-8 标志。
        self.assertEqual(len(old), len(new))
        data = self.source.read_bytes()
        self.assertEqual(data.count(old), 2)
        self.source.write_bytes(data.replace(old, new))

    def rejected(self, *exceptions):
        before = self.source.read_bytes()
        with self.assertRaises(exceptions):
            gbk.extract(self.source)
        self.assertEqual(self.source.read_bytes(), before)
        self.assertEqual(list(self.base.iterdir()), [self.source])

    def test_mixed_names(self):
        name = "中文/表格.txt"
        raw = name.encode("gbk")
        placeholder = "X" * len(raw)
        with zipfile.ZipFile(self.source, "w", zipfile.ZIP_DEFLATED) as archive:
            archive.writestr(placeholder, b"\x00\xff")
            archive.writestr("中文/", b"")
            archive.writestr("中文/原生🌱.txt", b"utf-8")
            archive.writestr("empty/", b"")
        self.replace(placeholder.encode(), raw)
        before = self.source.read_bytes()
        gbk.extract(self.source)
        self.assertEqual((self.dest / name).read_bytes(), b"\x00\xff")
        self.assertEqual((self.dest / "中文/原生🌱.txt").read_bytes(), b"utf-8")
        self.assertTrue((self.dest / "empty").is_dir())
        self.assertEqual(self.source.read_bytes(), before)
        self.assertEqual(set(self.base.iterdir()), {self.source, self.dest})

    def test_unsafe_paths(self):
        for name in (
            "../escape",
            "dir/../../escape",
            str(self.base / "abs"),
            "C:/file",
            "D:relative",
            r"..\bad",
            "//host/x",
            "a//b",
            "./a",
        ):
            with self.subTest(name=name):
                self.make(name)
                self.rejected(gbk.Refused)

    def test_nul_and_invalid_encoding(self):
        self.make("TEST")
        self.replace(b"TEST", b"X\x00YZ")
        self.rejected(gbk.Refused)
        self.make("TEST")
        self.replace(b"TEST", b"XYZ\xff")
        self.rejected(UnicodeError)

    def test_special_files(self):
        for kind in (stat.S_IFLNK, stat.S_IFIFO, stat.S_IFBLK, stat.S_IFDIR):
            item = zipfile.ZipInfo("link")
            item.external_attr = (kind | 0o755) << 16
            self.make(item, "link/file")
            self.rejected(gbk.Refused)
        item = zipfile.ZipInfo("junction")
        item.external_attr = stat.FILE_ATTRIBUTE_REPARSE_POINT
        self.make(item)
        self.rejected(gbk.Refused)

    def test_duplicate_and_conflicting_components(self):
        self.make("one", "two")
        self.replace(b"two", b"one")
        self.rejected(gbk.Refused)
        for names in (("a", "a/b"), ("a/b", "a")):
            self.make(*names)
            self.rejected(FileExistsError, NotADirectoryError)

    def test_existing_targets(self):
        self.make("test")
        self.dest.mkdir()
        with self.assertRaises(FileExistsError):
            gbk.extract(self.source)
        self.assertEqual(list(self.dest.iterdir()), [])
        self.dest.rmdir()
        self.dest.symlink_to("missing")
        with self.assertRaises(FileExistsError):
            gbk.extract(self.source)
        self.assertEqual(os.readlink(self.dest), "missing")
        self.dest.unlink()
        self.dest.write_bytes(b"keep")
        with self.assertRaises(FileExistsError):
            gbk.extract(self.source)
        self.assertEqual(self.dest.read_bytes(), b"keep")

    def test_race_at_publish(self):
        self.make("test")
        unpack = gbk.unpack

        def competing_directory(archive, root):
            unpack(archive, root)
            self.dest.mkdir()

        with (
            patch.object(gbk, "unpack", competing_directory),
            self.assertRaises(FileExistsError),
        ):
            gbk.extract(self.source)
        self.assertEqual(list(self.dest.iterdir()), [])
        self.assertEqual(set(self.base.iterdir()), {self.dest, self.source})

    def test_local_regular_zip_only(self):
        self.make("sample.txt")
        alias = self.base / "alias.zip"
        alias.symlink_to(self.source)
        with self.assertRaises(gbk.Refused):
            gbk.extract(alias)
        folder = self.base / "alias"
        folder.symlink_to(self.base)
        with self.assertRaises(gbk.Refused):
            gbk.extract(folder / self.source.name)
        with patch.object(gbk.Path, "read_bytes", return_value=b"mnt_id: 0"):
            with self.assertRaises(gbk.Refused):
                gbk.extract(self.source)
        self.assertFalse(self.dest.exists())
        for arg in (
            "sftp://example.invalid/foo.zip",
            "relative.zip",
            Path.home() / "Cloud/test.zip",
            self.base / ".." / "test.zip",
            self.base / "foo.7z",
        ):
            with self.assertRaises(gbk.Refused):
                gbk.extract(Path(arg))

    @unittest.skipUnless(shutil.which("zip"), "需要 Info-ZIP")
    def test_encrypted_after_plain(self):
        self.make("明文.txt")
        second = self.base / "second.txt"
        second.write_bytes(b"second")
        subprocess.run(
            ["zip", "-q", "-P", "fixture", self.source, second.name],
            cwd=self.base,
            check=True,
        )
        before = self.source.read_bytes()
        with zipfile.ZipFile(self.source) as archive:
            self.assertEqual([i.flag_bits & 1 for i in archive.infolist()], [0, 1])
        with patch.object(gbk.subprocess, "run") as notify, patch("sys.stderr"):
            self.assertEqual(gbk.main("notify", self.source), 1)
        self.assertIn("取消", notify.call_args.args[0][-1])
        self.assertEqual(self.source.read_bytes(), before)
        self.assertEqual(set(self.base.iterdir()), {self.source, second})

    def test_bad_crc_after_first_file(self):
        self.make("ok", "bad")
        data = self.source.read_bytes()
        index = data.rindex(b"sample")
        self.source.write_bytes(data[:index] + b"broken" + data[index + 6 :])
        self.rejected(zipfile.BadZipFile)

    def test_space_and_interruption(self):
        self.make("dir/ok")
        with patch.object(gbk.shutil, "disk_usage", return_value=Mock(free=0)):
            self.rejected(gbk.Refused)
        for error in (OSError(errno.ENOSPC, "full"), KeyboardInterrupt()):
            with patch.object(gbk.shutil, "copyfileobj", side_effect=error):
                self.rejected(type(error))

    def test_no_unsafe_publish_fallback(self):
        self.make("dir/file")
        with patch.object(
            gbk, "publish", side_effect=OSError(errno.EOPNOTSUPP, "unsupported")
        ):
            self.rejected(OSError)

    def test_directory_link_during_unpack(self):
        self.make("dir/file")
        unpack = gbk.unpack

        def inject(archive, root):
            os.symlink(self.base, "dir", dir_fd=root)
            unpack(archive, root)

        with patch.object(gbk, "unpack", inject):
            self.rejected(OSError)

    def test_foreign_stage(self):
        self.make("ok")
        foreign = self.base / ".extract-gbk-existing"
        foreign.mkdir()
        sentinel = foreign / "keep"
        sentinel.write_bytes(b"keep")
        with (
            patch.object(gbk.secrets, "token_hex", return_value="existing"),
            self.assertRaises(FileExistsError),
        ):
            gbk.extract(self.source)
        self.assertEqual(sentinel.read_bytes(), b"keep")

    def test_replaced_stage_name(self):
        self.make("ok")
        old = self.base / "moved"

        def interrupt(archive, root):
            (stage,) = self.base.glob(".extract-gbk-*")
            stage.rename(old)
            stage.mkdir()
            (stage / "keep").write_bytes(b"keep")
            raise KeyboardInterrupt

        with (
            patch.object(gbk, "unpack", interrupt),
            self.assertRaises(KeyboardInterrupt),
        ):
            gbk.extract(self.source)
        self.assertEqual(list(old.iterdir()), [])
        (stage,) = self.base.glob(".extract-gbk-*")
        self.assertEqual((stage / "keep").read_bytes(), b"keep")

    def test_error_notification(self):
        self.source.write_bytes(b"broken")
        with patch.object(gbk.subprocess, "run") as run, patch("sys.stderr"):
            self.assertEqual(gbk.main("notify", self.source), 1)
        self.assertEqual(run.call_args.args[0][0], "notify")
        self.assertNotIn(str(self.source), str(run.call_args))
        self.assertFalse(run.call_args.kwargs.get("shell"))


if __name__ == "__main__":
    unittest.main()
