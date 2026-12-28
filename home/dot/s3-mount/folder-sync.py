"""每个目录独立建基线，首次确认两端一致后才启用双向删除。"""
import fcntl
import hashlib
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import time

REMOTE = "warden-drive,root_folder_id=root:"
MARKERS = (".git", ".nosync", "pom.xml", "package.json", "Cargo.toml", "pyproject.toml")


def project_rules(folder):
    # rclone 的 --exclude-if-present 只识别普通文件，.git 通常是目录。
    def fail(error):
        raise error
    for root, dirs, files in os.walk(folder, onerror=fail):
        relative = Path(root).relative_to(folder)
        if set(MARKERS).intersection(dirs + files):
            if not relative.parts:
                raise ValueError("root marked local-only")
            dirs.clear()
            if "\n" in str(relative) or "\r" in str(relative):
                raise ValueError("unsafe filter path")
            yield "- /" + re.sub(r'([\\*?\[\]{}])', r'\\\1', str(relative)) + "/**"
            continue
        dirs[:] = [n for n in dirs if not n.startswith(".") and n not in
                   ("node_modules", "build", "target", "vendor", "dist", "venv", "__pycache__")
                   and (relative.parts or n not in ("Codex", "antigravity", "ChatGPT_codex_experiment"))]


def fingerprint(path):
    st = path.stat(follow_symlinks=False)
    return st.st_dev, st.st_ino, st.st_size, st.st_mtime_ns, st.st_ctime_ns


def in_use(path):
    # 上次修改时间较早的文件仍可能被长时间写入。
    return subprocess.run(["fuser", "-s", str(path)]).returncode != 1


def archive(folder, remote, run):
    # 只处理已静置的独立普通文件。同名冲突、缺少散列或上传过程中有改动均保留本地。
    pending = 0
    for path in folder.rglob("*"):
        relative = path.relative_to(folder)
        if (any(part.startswith(".") for part in relative.parts) or
                path.suffix.lower() in {".tmp", ".part", ".partial", ".crdownload"} or
                path.is_symlink() or not path.is_file()):
            continue
        if time.time() - path.stat().st_mtime < 600 or in_use(path):
            pending += 1
            continue
        before = fingerprint(path)
        dest = remote + "/" + str(relative)
        run("copyto", str(path), dest, "--immutable", "--checksum")
        item = json.loads(run("lsjson", dest, "--stat", "--hash"))
        with path.open("rb") as f:
            digest = hashlib.file_digest(f, "sha256").hexdigest()
        if (item["Size"] != before[2] or item.get("Hashes", {}).get("sha256") != digest
                or in_use(path) or fingerprint(path) != before):
            raise ValueError("backup verification failed")
        path.unlink()
    return pending


def sync(name, rules, config, state):
    folder = Path.home() / name
    target = REMOTE + name
    status = state / "status.json"
    phase = "backup" if name == "Backups" else "sync"
    ready = state / "verified"
    pending = 0

    def publish(stage, stats=None):
        data = dict(stage=stage, at=int(time.time()), waiting=pending,
                    last=int(ready.stat().st_mtime) if ready.exists() else 0)
        if stats:
            data["live"] = [
                dict(name=Path(row["name"]).name, bytes=row.get("bytes"), size=row.get("size"),
                     speed=row.get("speedAvg") or row.get("speed"),
                     kind="upload" if str(row.get("srcFs", "")).startswith(("/", ":local", "local:")) else
                          "download" if str(row.get("dstFs", "")).startswith(("/", ":local", "local:")) else "other")
                for row in (stats.get("transferring") or []) if row.get("name")
            ]
            for key in ("transfers", "totalTransfers", "bytes", "totalBytes", "speed"):
                data[key] = stats.get(key, 0)
        temp = status.with_suffix(".tmp")
        temp.write_text(json.dumps(data))
        temp.replace(status)

    def run(*args):
        cmd = ["rclone", *args, "--config", str(config), "--drive-skip-gdocs", "--drive-skip-shortcuts",
               "--transfers", "4", "--checkers", "4", "--tpslimit", "5", "--tpslimit-burst", "6",
               "--drive-chunk-size", "16M", "--stats", "2s", "--log-level", "INFO", "--color", "NEVER", "--stats-log-level", "NOTICE",
               "--use-json-log", "--retries", "3"]
        publish(phase)
        # 双向任务按阶段复制。只保留传输事件，不把扫描到的所有路径写入日志。
        direction = "other"
        if args[0] in ("copy", "copyto"):
            direction = "download" if str(args[1]).startswith(REMOTE) else "upload"
        with subprocess.Popen(cmd, stderr=subprocess.PIPE, stdout=subprocess.PIPE) as proc:
            for line in proc.stderr:
                try:
                    event = json.loads(line)
                except ValueError:
                    continue
                msg = event.get("msg", "")
                if args[0] == "bisync" and not event.get("object"):
                    phase_copy = re.fullmatch(
                        r"-\s+Path([12])\s+(?:Do queued copies to|Resync is copying files to)\s+- Path[12]", msg)
                    if phase_copy:
                        direction = "upload" if phase_copy[1] == "1" else "download"
                stats = event.get("stats")
                copied = msg.startswith("Copied (") and "server-side" not in msg.lower()
                failed = event.get("level") == "error" and "failed to copy" in msg.lower()
                if event.get("object") and (copied or failed):
                    event["transfer"] = direction
                    line = (json.dumps(event) + "\n").encode()
                elif event.get("level") == "info" and not stats:
                    continue
                with (state / "run.log").open("ab") as log:
                    log.write(line)
                if stats:
                    publish(phase, stats)
            output = proc.stdout.read()
            if proc.wait():
                raise RuntimeError("rclone " + args[0] + " failed")
            return output

    try:
        publish(phase)
        if (folder.is_symlink() or not folder.is_dir() or
                (name in ("Documents", "Pictures") and
                 subprocess.run(["mountpoint", "-q", str(folder)]).returncode)):
            raise ValueError("missing local directory or mount")
        if name == "Backups":
            pending = archive(folder, target + "/Computers/warden", run)
        else:
            filters = state / "filters"
            filters.write_text("".join(pattern + "\n" for pattern in project_rules(folder)) + Path(rules).read_text())
            args = ["--filter-from", str(filters), "--ignore-case"]
            extra = []
            if not ready.exists():
                phase = "seed"
                run("copy", str(folder), target, "--immutable", "--checksum", *args)
                run("copy", target, str(folder), "--immutable", "--checksum", *args)
                phase = "verify"
                run("check", str(folder), target, *args)
                extra = ["--resync"]
            stamp = time.strftime("%Y%m%d-%H%M%S")
            phase = "sync"
            run("bisync", str(folder), target, "--workdir", str(state / "listings"),
                "--backup-dir1", str(state / "versions" / stamp),
                "--backup-dir2", REMOTE + "Backups/Computers/warden-versions/" + name + "/" + stamp,
                "--max-delete", "20", "--resilient", "--recover", "--create-empty-src-dirs", *extra, *args)
        ready.touch()
        publish("deferred" if pending else "ok")
    except Exception:
        publish("error")
        raise


def main():
    os.umask(0o077)
    name, rules, source = sys.argv[1:]
    if name not in ("Documents", "Pictures", "Videos", "Music", "Archive", "Backups"):
        raise ValueError("unexpected directory")
    state = Path.home() / ".local/state/warden-sync" / name
    state.mkdir(parents=True, exist_ok=True)
    with (state / "lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return
        # 换 inode，让监控器能区分新一轮和上次的增量日志。
        fresh = state / "run.new"
        fresh.write_text("")
        fresh.replace(state / "run.log")
        config = Path(os.environ["RUNTIME_DIRECTORY"]) / "drive.conf"
        shutil.copyfile(source, config)
        sync(name, rules, config, state)


if __name__ == "__main__":
    main()
