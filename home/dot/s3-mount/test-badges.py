"""只使用合成事件，不访问真实挂载或活动账本。"""
from activity import mount_badges, MOUNTS, PRIMARY, Ledger, collect
from datetime import datetime
import hashlib
from unittest.mock import patch
from pathlib import Path
import unittest


def key(relative):
    return hashlib.sha256(relative.encode()).hexdigest()


def event(name, age=1, **kw):
    values = dict(name=name, srcFs="drive:", bytes=99, size=99,
                  completed_at=datetime.fromtimestamp(100000-age).isoformat())
    values.update(kw)
    return values


def snapshot(live=(), queued=(), recent=(), cache=None):
    return mount_badges("Documents", dict(transferring=live), dict(queue=queued),
                        dict(transferred=recent), cache or {}, 100000)


class Badges(unittest.TestCase):
    def test_disambiguation(self):
        data = snapshot([dict(name="甲/同名", srcFs="drive:"), dict(name="乙/同名", dstFs="drive:")])
        self.assertEqual(data[key("Documents")], "sync")
        for parent, direction in [("甲", "download"), ("乙", "upload")]:
            self.assertEqual(data[key("Documents/" + parent)], direction)
            self.assertEqual(data[key("Documents/" + parent + "/同名")], direction)
        self.assertEqual(len(data), 5)
        self.assertTrue(all(len(k) == 64 for k in data))

    def test_completion(self):
        recent = [event("ok"), event("short", bytes=42), event("checked", checked=True),
                  event("old", age=7), event("oldFailure", age=301, error="timeout"),
                  event("future", age=-10), event("noop", size=0, bytes=0)]
        self.assertEqual(snapshot(recent=recent), {key("Documents/ok"): "done", key("Documents"): "done"})

    def test_queue(self):
        failure = event("a", error="offline")
        self.assertEqual(snapshot(recent=[failure])[key("Documents/a")], "failed")
        self.assertEqual(snapshot(recent=[event("a", age=0), failure])[key("Documents/a")], "done")
        for item, expected in [({}, "waiting"), ({"tries":1}, "failed"), ({"uploading":True}, "upload")]:
            data = snapshot(queued=[dict(name="a", **item)], recent=[failure])
            self.assertEqual(data[key("Documents/a")], expected)
        self.assertEqual(snapshot(cache={"erroredFiles": 2}), {key("Documents"): "failed"})

    def test_mixed_and_invalid(self):
        self.assertEqual(snapshot(queued=[dict(name=n) for n in ("", "../x", "/foo", "x//b")]), {})
        items = snapshot(live=[dict(name="a", dstFs="drive:")], queued=[dict(name="a", tries=3)])
        self.assertEqual(items[key("Documents/a")], "upload")

    def test_disconnected(self):
        db = Ledger(":memory:")
        self.addCleanup(db.db.close)
        badges = {}
        with patch.object(Path, "is_mount", return_value=False), patch.object(db, "folder", return_value=[]), \
                patch("activity.rc") as rc:
            result, status = collect(db, Path("runtime"), Path("state"), badges)
        rc.assert_not_called()
        self.assertFalse(badges)
        self.assertFalse(status["available"])
        self.assertEqual(set(result["missing"]), set(MOUNTS))

    def test_primary_stats_unavailable(self):
        db = Ledger(":memory:")
        self.addCleanup(db.db.close)

        def sample(path, endpoint):
            if endpoint == "vfs/stats":
                return dict(diskCache=dict(uploadsQueued=1, uploadsInProgress=0, erroredFiles=0))
            if endpoint == "vfs/queue":
                return dict(queue=[dict(name="sample")])
            if endpoint == "core/stats" and path.parent.name == "warden-" + PRIMARY.lower():
                raise OSError("offline")
            return {}

        badges = {}
        with patch("activity.rc", side_effect=sample), patch.object(Path, "is_mount", return_value=True), \
                patch.object(db, "folder", return_value=[]):
            result, status = collect(db, Path("runtime"), Path("state"), badges)
        self.assertTrue(status["available"])
        self.assertEqual(status["waiting"], 1)
        self.assertFalse(result["missing"])
        self.assertNotIn(key(PRIMARY), badges)
        self.assertEqual(badges[key("Documents/sample")], "waiting")

    def test_coverage(self):
        db = Ledger(":memory:")
        self.addCleanup(db.db.close)
        def sample(path, endpoint):
            if endpoint == "vfs/stats":
                return dict(diskCache=dict(uploadsQueued=0, uploadsInProgress=0, erroredFiles=0))
            if endpoint == "core/stats":
                return dict(transferring=[dict(name="目录/同名",srcFs="drive:")])
            return {}
        badges = {}
        with patch("activity.rc",side_effect=sample), patch.object(Path,"is_mount",return_value=True), \
                patch.object(db,"folder",return_value=[]):
            result, status = collect(db,Path("runtime"),Path("state"),badges)
        for folder in MOUNTS:
            self.assertEqual(badges[key(folder + "/目录/同名")], "download")
        self.assertNotIn(key("Backups"), badges)
        self.assertNotIn("目录/", str(result))
        self.assertNotIn("目录/", str(status))


if __name__ == "__main__":
    unittest.main()
