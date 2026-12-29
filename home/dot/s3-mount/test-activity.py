"""仅使用临时目录和模拟的 RC 数据。"""
from activity import Ledger, collect, link_monitor, mount_live
from unittest.mock import patch
from datetime import datetime, timedelta
from pathlib import Path
import json
import runpy
import tempfile
import time
import unittest

HERE = Path(__file__).resolve().parent
folder_tests = runpy.run_path(str(HERE / "test-folders.py"))


class Activity(unittest.TestCase):
    def test_local_bisync(self):
        task = folder_tests["FolderSync"]()
        task.setUp()
        self.addCleanup(task.doCleanups)
        ledger = Ledger(":memory:")
        self.addCleanup(ledger.db.close)
        (task.local / "base.txt").write_text("base")
        task.cycle()
        ledger.folder(task.state, time.time())
        (task.state / "run.log").write_text("")
        (task.local / "first.txt").write_text("out")
        (task.remote / "second.txt").write_text("incoming")
        task.cycle()
        ledger.offsets.clear()
        ledger.folder(task.state, time.time())
        ledger.folder(task.state, time.time())
        data = ledger.snapshot(time.time())
        self.assertEqual(data["today"], dict(upload=7, download=8, count=3))
        self.assertEqual({r["name"] for r in data["recent"]}, {"first.txt","second.txt","base.txt"})

    def test_history(self):
        now = time.time()
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "sample.sqlite"
            row = dict(name="nested/example.txt", bytes=100, srcFs="remote:",
                       completed_at=datetime.fromtimestamp(now).isoformat())
            payload = dict(transferred=[row, dict(row, checked=True), dict(row, error="private failure details"),
                                        dict(row, completed_at=(datetime.fromtimestamp(now)-timedelta(days=1)).isoformat())])
            for _ in range(2):
                db = Ledger(path)
                db.mounted("Sample", payload)
                result = db.snapshot(now)
                db.db.commit()
                db.db.close()
            self.assertEqual(result["today"], dict(download=100, upload=0, count=1))
            self.assertEqual(len(result["recent"]),3)
            self.assertNotIn("nested/", json.dumps(result))
            self.assertNotIn("private failure details", json.dumps(result))

    def test_direct_mounts(self):
        db = Ledger(":memory:")
        self.addCleanup(db.db.close)

        def sample(path, endpoint):
            self.assertNotEqual(path.parent.name, "rclone-monitor")
            if endpoint == "vfs/stats":
                return dict(diskCache=dict(uploadsQueued=1, uploadsInProgress=0, erroredFiles=0))
            if endpoint == "vfs/queue":
                return dict(queue=[dict(name="sample", uploading=False)])
            return {}

        with patch("activity.rc", side_effect=sample), patch.object(Path, "is_mount", return_value=True), \
                patch.object(db, "folder", return_value=[]) as folder:
            result, summary = collect(db, Path("runtime"), Path("state"))
        self.assertEqual({call.args[0].name for call in folder.call_args_list}, {"Backups"})
        self.assertEqual({row["folder"] for row in result["live"]}, {"Videos", "Music", "Archive", "Pictures", "Documents"})
        self.assertFalse(result["missing"])
        self.assertEqual(result["mount"], str(Path.home() / "Share"))
        self.assertEqual(summary["mount"], result["mount"])
        self.assertTrue(summary["available"])
        self.assertEqual(summary["waiting"], 1)
        self.assertEqual({row["name"] for row in summary["folders"]},
                         {"Videos", "Music", "Archive", "Pictures", "Share", "Documents", "Backups"})

    def test_not_mounted(self):
        db = Ledger(":memory:")
        self.addCleanup(db.db.close)
        with patch.object(Path, "is_mount", return_value=False), patch.object(db, "folder", return_value=[]), \
                patch("activity.rc") as rc:
            result, summary = collect(db, Path("runtime"), Path("state"))
        rc.assert_not_called()
        self.assertFalse(summary["available"])
        self.assertIn("Share", result["missing"])
        self.assertNotIn("Cloud", result["missing"])

    def test_monitor_endpoint(self):
        with tempfile.TemporaryDirectory() as tmp:
            runtime = Path(tmp)
            endpoint = runtime / "rclone-monitor/rc.sock"
            endpoint.parent.mkdir()
            link_monitor(runtime)
            link_monitor(runtime)
            self.assertEqual(endpoint.resolve(), runtime / "warden-share/rc.sock")
            endpoint.unlink()
            endpoint.write_text("occupied")
            with self.assertRaises(FileExistsError):
                link_monitor(runtime)
            self.assertEqual(endpoint.read_text(), "occupied")

    def test_live(self):
        row = dict(name="demo", bytes=50, size=100, srcFs=":local{test}:/cache", dstFs="remote:", speed=10)
        live = mount_live("Share", dict(transferring=[row]),dict(queue=[dict(name="demo",uploading=True)]))
        self.assertEqual(live[0]["folder"], "Share")
        pending = mount_live("Videos", {}, dict(queue=[dict(name="clip.mp4", uploading=False)]))
        self.assertEqual(pending[0]["folder"], "Videos")
        self.assertTrue(pending[0]["waiting"])
        self.assertEqual(len(live),1)
        self.assertEqual(live[0]["kind"],"upload")
        with tempfile.TemporaryDirectory() as tmp:
            d = Path(tmp)
            data = dict(at=time.time(), stage="sync", live=live)
            (d / "status.json").write_text(json.dumps(data))
            db = Ledger(":memory:")
            self.addCleanup(db.db.close)
            self.assertEqual(len(db.folder(d,time.time())),1)
            self.assertEqual(db.folder(d,time.time()+60),[])
            data["stage"]="error"
            (d / "status.json").write_text(json.dumps(data))
            db.folder(d,time.time())
            self.assertTrue(db.snapshot(time.time())["recent"][0]["failed"])
            data.update(stage="ok", last=time.time()+1)
            (d / "status.json").write_text(json.dumps(data))
            db.folder(d,time.time())
            self.assertTrue(db.snapshot(time.time())["failures"][0]["recovered"])

    def test_retries(self):
        db = Ledger(":memory:")
        self.addCleanup(db.db.close)
        now = time.time()
        def event(i, size):
            return dict(name="demo", bytes=size, size=100, srcFs="remote:",
                        completed_at=datetime.fromtimestamp(now - 100 + i).isoformat())
        db.mounted("Sample", dict(transferred=[dict(event(0, 5), error="failed")]
                                  + [event(i, 10) for i in range(1, 40)]))
        snapshot = db.snapshot(now)
        self.assertEqual(len(snapshot["recent"]), 30)
        self.assertFalse(snapshot["failures"][0]["recovered"])
        db.mounted("Sample", dict(transferred=[event(41, 100)]))
        self.assertTrue(db.snapshot(now)["failures"][0]["recovered"])


if __name__ == "__main__":
    unittest.main()
