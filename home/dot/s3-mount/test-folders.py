"""使用一次性本地目录测试同步、项目排除和备份释放，不连接 Drive。"""
import hashlib
import json
import os
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
sync = runpy.run_path(str(HERE / "folder-sync.py"))["sync"]


class FolderSync(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.local = self.home / "Music"
        self.remote = self.home / "remote/Music"
        self.state = self.home / "state"
        for folder in (self.local, self.remote, self.state):
            folder.mkdir(parents=True)
        env = patch.dict(os.environ, HOME=str(self.home))
        env.start()
        self.addCleanup(env.stop)
        root = patch.dict(sync.__globals__, REMOTE=str(self.remote.parent) + "/")
        root.start()
        self.addCleanup(root.stop)

    def cycle(self):
        sync("Music", str(HERE / "folders.rules"), "/dev/null", self.state)

    def test_both_ways(self):
        project = self.local / "sample [1]"
        (project / ".git").mkdir(parents=True)
        (project / "notes.md").write_text("private")
        (self.local / "api-key.txt").write_text("example")
        (self.local / "first.txt").write_text("a")
        (self.remote / "second.md").write_text("b")
        self.cycle()
        self.assertEqual((self.remote / "first.txt").read_text(), "a")
        self.assertEqual((self.local / "second.md").read_text(), "b")
        self.assertFalse((self.remote / project.name / "notes.md").exists())
        self.assertFalse((self.remote / "api-key.txt").exists())
        (self.remote / "third.pdf").write_text("c")
        (self.local / "fourth.PNG").write_text("d")
        self.cycle()
        self.assertEqual((self.local / "third.pdf").read_text(), "c")
        self.assertEqual((self.remote / "fourth.PNG").read_text(), "d")

    def test_versions_on_both_sides(self):
        for i in range(20):
            (self.local / f"{i}.md").write_text(str(i))
        self.cycle()
        (self.remote / "3.md").unlink()
        (self.local / "9.md").unlink()
        (self.local / "4.md").write_text("local change")
        (self.remote / "5.md").write_text("remote change")
        self.cycle()
        for folder in (self.remote, self.local):
            self.assertFalse((folder / "3.md").exists())
            self.assertFalse((folder / "9.md").exists())
            self.assertEqual((folder / "4.md").read_text(), "local change")
            self.assertEqual((folder / "5.md").read_text(), "remote change")
        versions = self.remote.parent / "Backups/Computers/warden-versions/Music"
        for root, expected in ((self.state / "versions", {"3", "5"}), (versions, {"4", "9"})):
            self.assertEqual({p.read_text() for p in root.rglob("*.md")}, expected)

    def test_large_delete_is_blocked(self):
        for i in range(20):
            (self.local / f"{i}.md").write_text(str(i))
        self.cycle()
        for i in range(12):
            (self.remote / f"{i}.md").unlink()
        with self.assertRaises(RuntimeError):
            self.cycle()
        self.assertEqual(len(list(self.local.glob("*.md"))), 20)
        status = json.loads((self.state / "status.json").read_text())
        self.assertEqual(status["stage"], "error")

    def test_existing_conflict(self):
        for folder in (self.local, self.remote):
            (folder / "conflict.md").write_text(str(folder))
        with self.assertRaises(RuntimeError):
            self.cycle()
        self.assertFalse((self.state / "verified").exists())
        for folder in (self.local, self.remote):
            self.assertEqual((folder / "conflict.md").read_text(), str(folder))

    def test_backup_release(self):
        source = self.local / "demo.bin"
        source.write_bytes(b"demo")
        digest = hashlib.sha256(b"demo").hexdigest()
        def run(*args):
            return json.dumps({"Size": 4, "Hashes": {"sha256": result}})
        archive = sync.__globals__["archive"]
        with patch.dict(sync.__globals__, in_use=lambda path: False):
            self.assertEqual(archive(self.local, "test", run), 1)
            os.utime(source, (0, 0))
            result = "mismatch"
            with self.assertRaises(ValueError):
                archive(self.local, "test", run)
            self.assertTrue(source.exists())
            result = digest
            archive(self.local, "test", run)
            self.assertFalse(source.exists())


if __name__ == "__main__":
    unittest.main()
