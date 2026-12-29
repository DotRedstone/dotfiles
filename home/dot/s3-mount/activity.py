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


FOLDERS = ("Backups",)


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


def mount_live(folder, stats, queue):
    live = []
    active = set()
    for row in stats.get("transferring") or []:
        kind = direction(row)
        if kind == "upload":
            active.add(row["name"])
        live.append(dict(folder=folder, name=Path(row["name"]).name, kind=kind,
                         bytes=row.get("bytes"), size=row.get("size"), speed=row.get("speedAvg") or row.get("speed")))
    for row in queue.get("queue") or []:
        if row["name"] not in active:
            live.append(dict(folder=folder, name=Path(row["name"]).name, kind="upload", size=row.get("size"),
                             waiting=not row.get("uploading"), eta=row.get("expiry")))
    return live


def mount_badges(folder, stats, queue, history, cache, now):
    """只输出路径摘要。短读、目录探测和过期历史都不能证明整项传输成功。"""
    latest = {}
    for row in history.get("transferred") or []:
        if row.get("checked") or row.get("what", "transferring") != "transferring":
            continue
        name = row.get("name")
        if not name or not row.get("completed_at"):
            continue
        at = stamp(row["completed_at"])
        if not 0 <= now - at < 300 or (name in latest and latest[name][0] >= at):
            continue
        kind = direction(row)
        complete = kind != "other" and row.get("size", -1) == row.get("bytes") and (row.get("size") or 0) > 0
        state = "failed" if row.get("error") else ("done" if now - at < 6 and complete else "")
        latest[name] = at, state

    states = {name: {state} for name, (_, state) in latest.items() if state}
    live = {}
    for row in queue.get("queue") or []:
        if row.get("name"):
            state = "upload" if row.get("uploading") else "failed" if row.get("tries") else "waiting"
            live.setdefault(row["name"], set()).add(state)
    for row in stats.get("transferring") or []:
        if row.get("name"):
            kind = direction(row)
            flags = live.setdefault(row["name"], set())
            if kind == "upload":
                flags.difference_update(("waiting", "failed"))
            flags.add("sync" if kind == "other" else kind)
    states.update(live)

    # 仅汇总出现活动的路径，不枚举远端目录，也不把挂载级错误归到某个文件。
    tree = {}
    if cache.get("erroredFiles"):
        tree[folder] = {"failed"}
    for name, flags in states.items():
        parts = name.split("/")
        if len(parts) > 128 or any(part in ("", ".", "..") for part in parts):
            continue
        key = folder
        tree.setdefault(key, set()).update(flags)
        for part in parts:
            key += "/" + part
            tree.setdefault(key, set()).update(flags)

    def pick(flags):
        if "failed" in flags:
            return "failed"
        if {"upload", "download"} <= flags or "sync" in flags:
            return "sync"
        return next(k for k in ("upload", "download", "waiting", "done") if k in flags)

    return {hashlib.sha256(path.encode()).hexdigest(): pick(flags) for path, flags in tree.items()}


def folder_status(base, now):
    name = base.name
    result = {"name": name, "mode": "backup" if name == "Backups" else "sync"}
    try:
        data = json.loads((base / "status.json").read_text())
        data.pop("live", None)
        if data["stage"] not in ("error", "ok", "deferred") and now - data["at"] > 180:
            data["stage"] = "unknown"
        if data["stage"] in ("ok", "deferred") and now - data["at"] > 3600:
            data["stage"] = "unknown"
        return {**result, **data}
    except (OSError, ValueError, KeyError, TypeError):
        return dict(result, stage="pending")


# Share 的实时队列由顶栏插件读取，其余五个入口在这里补齐。
MOUNTS = ("Share", "Pictures", "Music", "Videos", "Archive", "Documents")
PRIMARY = MOUNTS[0]
ERRORS = (OSError, http.client.HTTPException, ValueError, KeyError, TypeError)


def publish(path, data):
    tmp = path.with_suffix(".warden.tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False))
    tmp.replace(path)


def collect(ledger, runtime, root, badges=None):
    now = time.time()
    live, missing, folders, primary_queue = [], [], [], []
    with ledger.db:
        for name in FOLDERS:
            try:
                folders.append(folder_status(root / name, now))
                live.extend(ledger.folder(root / name, now))
            except ERRORS:
                missing.append(name)
        for name in MOUNTS:
            sock = runtime / ("warden-" + name.lower()) / "rc.sock"
            status = dict(name=name, mode="mount", stage="unknown")
            folders.append(status)
            try:
                if not (Path.home() / name).is_mount():
                    raise OSError("missing mount")
                cache = rc(sock, "vfs/stats")["diskCache"]
                queue = rc(sock, "vfs/queue")
                history = rc(sock, "core/transferred")
                ledger.mounted(name, history)
                stats = {}
                if name == PRIMARY:
                    primary_queue = queue.get("queue") or []
                else:
                    stats = rc(sock, "core/stats")
                    live.extend(mount_live(name, stats, queue))
                if badges is not None:
                    try:
                        if name == PRIMARY:
                            stats = rc(sock, "core/stats")
                        badges.update(mount_badges(name, stats, queue, history, cache, now))
                    except ERRORS:
                        pass
                pending = cache["uploadsQueued"] + cache["uploadsInProgress"]
                status.update(stage="error" if cache["erroredFiles"] else ("writing" if pending else "mounted"),
                              waiting=pending)
            except ERRORS:
                missing.append(name)
        activity = ledger.snapshot(now)
    mount = str(Path.home() / PRIMARY)
    activity.update(mount=mount, live=live, missing=missing)
    # 历史账本保持完整，顶栏只展示当前入口的事件。
    for key in ("recent", "failures"):
        activity[key] = [r for r in activity[key] if r["folder"] in MOUNTS + FOLDERS]
    status = dict(at=int(now), direct=True, provider="google-drive", mount=mount,
                  available=PRIMARY not in missing, folders=folders,
                  active=sum(bool(q.get("uploading")) for q in primary_queue),
                  waiting=sum(not q.get("uploading") for q in primary_queue),
                  alarm="retry" if any(q.get("tries", 0) >= 3 for q in primary_queue) else "")
    return activity, status


def link_monitor(runtime):
    # DMS 自动连接模式约定此私有套接字；Share 重启后仍指向同一路径。
    link = runtime / "rclone-monitor/rc.sock"
    target = f"../warden-{PRIMARY.lower()}/rc.sock"
    if not link.is_symlink():
        link.symlink_to(target)
    if os.readlink(link) != target:
        raise RuntimeError("monitor endpoint in use")


def main():
    os.umask(0o077)
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    root = Path.home() / ".local/state/warden-sync"
    root.mkdir(parents=True, exist_ok=True)
    link_monitor(runtime)
    ledger = Ledger(root / "activity.sqlite")
    while True:
        badges = {}
        activity, status = collect(ledger, runtime, root, badges)
        # 独立快照有体积上限。活动和错误优先于短暂的完成提示。
        if len(badges) > 8192:
            badges = dict(sorted(badges.items(), key=lambda item: item[1] == "done")[:8192])
        publish(runtime / "warden-drive-badges.json", dict(at=status["at"], items=badges))
        publish(runtime / "rclone-activity.json", activity)
        publish(runtime / "rclone-monitor.json", status)
        time.sleep(2)


if __name__ == "__main__":
    main()
