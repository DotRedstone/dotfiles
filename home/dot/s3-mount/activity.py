"""只读采集挂载与同步活动。只保存文件基名、方向、计数和不可逆的去重标识。"""
import hashlib
import http.client
import json
import os
from datetime import datetime, timedelta
from pathlib import Path
import re
import socket
import sqlite3
import time


FOLDERS = ("Documents", "Pictures", "Videos", "Music", "Archive", "Backups")


def stamp(value):
    return datetime.fromisoformat(value).timestamp()


def identity(*fields):
    return hashlib.sha256(json.dumps(fields).encode()).hexdigest()


def direction(row):
    src, dst = row.get("srcFs"), row.get("dstFs")
    def local(value):
        return bool(re.match(r"^(?:/|:local(?:[:{,]|$)|local:)", value or "", re.I))
    if local(src) and not local(dst):
        return "upload"
    if local(dst) and not local(src):
        return "download"
    if not src and dst:
        return "upload"
    if not dst and src:
        return "download"
    return "other"


def rc(path, method):
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(2)
        sock.connect(str(path))
        conn = http.client.HTTPConnection("localhost")
        conn.sock = sock
        conn.request("POST", "/" + method, b"{}", {"Content-Type": "application/json"})
        response = conn.getresponse()
        if response.status != 200:
            raise OSError("RC unavailable")
        return json.loads(response.read())


class Ledger:
    def __init__(self, path):
        self.db = sqlite3.connect(path)
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS events (
                id TEXT PRIMARY KEY, at REAL, folder TEXT, name TEXT,
                kind TEXT, bytes INTEGER, failed INTEGER, target TEXT);
            CREATE INDEX IF NOT EXISTS by_time ON events(at);
            CREATE TABLE IF NOT EXISTS meta (start REAL);
            CREATE INDEX IF NOT EXISTS retries ON events(target, failed, at);
        """)
        self.db.execute("INSERT INTO meta SELECT ? WHERE NOT EXISTS (SELECT 1 FROM meta)", (time.time(),))
        self.start = self.db.execute("SELECT start FROM meta").fetchone()[0]
        self.db.commit()
        self.offsets = {}
        self.success = {}

    def add(self, folder, name, kind, size, when, failed=False, started="", scope=()):
        at = stamp(when)
        if at < time.time() - 48 * 3600:
            return
        target = identity(folder, name, kind, *scope)
        key = identity(target, started, when, size, failed)
        self.db.execute("INSERT OR IGNORE INTO events VALUES (?,?,?,?,?,?,?,?)",
                        (key, at, folder, Path(name).name[:255], kind, max(0, int(size or 0)), bool(failed), target))

    def mounted(self, folder, data):
        for row in data.get("transferred") or []:
            if row.get("checked") or row.get("what", "transferring") != "transferring":
                continue
            if row.get("name") and row.get("completed_at"):
                partial = not row.get("error") and row.get("size", -1) != row.get("bytes")
                self.add(folder, row["name"], direction(row), row.get("bytes"), row["completed_at"],
                         bool(row.get("error")), row.get("started_at", ""),
                         (row.get("srcFs"), row.get("dstFs"), row.get("size"), partial))

    def folder(self, path, now):
        name = path.name
        log = path / "run.log"
        if log.exists():
            with log.open("rb") as f:
                st = os.fstat(f.fileno())
                inode, cursor = self.offsets.get(name, (None, 0))
                if inode == st.st_ino and cursor <= st.st_size:
                    f.seek(cursor)
                for line in f:
                    if not line.endswith(b"\n"):
                        f.seek(-len(line), 1)
                        break
                    try:
                        event = json.loads(line)
                        if event.get("transfer") and event.get("object"):
                            self.add(name, event["object"], event["transfer"], event.get("size"),
                                     event["time"], event.get("level") == "error")
                    except (ValueError, KeyError, TypeError):
                        continue
                self.offsets[name] = st.st_ino, f.tell()
        status = json.loads((path / "status.json").read_text())
        self.success[name] = status.get("last", 0)
        if status["stage"] == "error":
            self.add(name, "", "other", 0, datetime.fromtimestamp(status["at"]).astimezone().isoformat(), True)
        if status["stage"] not in ("seed", "sync", "backup") or not 0 <= now - status["at"] < 12:
            return []
        return [dict(row, folder=name) for row in status.get("live", [])]

    def snapshot(self, now):
        day = datetime.fromtimestamp(now).replace(hour=0, minute=0, second=0, microsecond=0)
        midnight = day.timestamp()
        self.db.execute("DELETE FROM events WHERE at < ?", (now - 48 * 3600,))
        totals = {"upload": 0, "download": 0, "count": 0}
        for kind, count, size in self.db.execute("""
                SELECT kind, count(*), sum(bytes) FROM events
                WHERE at >= ? AND at < ? AND NOT failed AND kind IN ('upload','download') GROUP BY kind
                """, (midnight, (day + timedelta(days=1)).timestamp())):
            totals[kind] = size
            totals["count"] += count
        def history(only_failed):
            query = "SELECT * FROM events " + ("WHERE failed " if only_failed else "")
            rows = []
            for key, at, folder, name, kind, size, failed, target in self.db.execute(
                    query + "ORDER BY at DESC, rowid DESC LIMIT 30"):
                recovered = False
                if failed:
                    if not name:
                        recovered = self.success.get(folder, 0) > at
                    else:
                        recovered = self.db.execute(
                            "SELECT 1 FROM events WHERE target=? AND failed=0 AND at>? AND bytes>=? LIMIT 1",
                            (target, at, size)).fetchone() is not None
                rows.append(dict(id=key, time=int(at * 1000), folder=folder, name=name, kind=kind,
                                 size=size, failed=bool(failed), target=target, recovered=recovered))
            return rows
        return dict(at=int(now), since=int(max(midnight, self.start)), today=totals,
                    recent=history(False), failures=history(True))


def share_live(stats, queue):
    live = []
    active = set()
    for row in stats.get("transferring") or []:
        kind = direction(row)
        if kind == "upload":
            active.add(row["name"])
        live.append(dict(folder="Share", name=Path(row["name"]).name, kind=kind,
                         bytes=row.get("bytes"), size=row.get("size"), speed=row.get("speedAvg") or row.get("speed")))
    for row in queue.get("queue") or []:
        if row["name"] not in active:
            live.append(dict(folder="Share", name=Path(row["name"]).name, kind="upload", size=row.get("size"),
                             waiting=not row.get("uploading"), eta=row.get("expiry")))
    return live


def collect(ledger, runtime, root):
    live, missing = [], []
    with ledger.db:
        for name in FOLDERS:
            try:
                live.extend(ledger.folder(root / name, time.time()))
            except (OSError, ValueError, KeyError, TypeError):
                missing.append(name)
        for name, directory in (("Cloud", "rclone-monitor"), ("Share", "warden-share")):
            path = runtime / directory / "rc.sock"
            try:
                ledger.mounted(name, rc(path, "core/transferred"))
                # 主挂载实时队列已经由插件直接读取。
                if name == "Share":
                    live.extend(share_live(rc(path, "core/stats"), rc(path, "vfs/queue")))
            except (OSError, http.client.HTTPException, ValueError, KeyError, TypeError):
                missing.append(name)
        result = ledger.snapshot(time.time())
    result.update(mount=str(Path.home() / "Cloud"), live=live, missing=missing)
    return result


def main():
    os.umask(0o077)
    root = Path.home() / ".local/state/warden-sync"
    root.mkdir(parents=True, exist_ok=True)
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    ledger = Ledger(root / "activity.sqlite")
    target = runtime / "rclone-activity.json"
    while True:
        result = collect(ledger, runtime, root)
        temp = target.with_suffix(".tmp")
        temp.write_text(json.dumps(result, ensure_ascii=False))
        temp.replace(target)
        time.sleep(2)


if __name__ == "__main__":
    main()
