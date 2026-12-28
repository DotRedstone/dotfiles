"""只读采集上游写回状态。失败时保留旧时间戳，禁止用空队列代替未知状态。"""
import json
import os
from pathlib import Path
import subprocess
import sys
import time


def snapshot(previous, now, script):
    quota = previous.get("quota") or {}
    mode = "quota" if now - quota.get("at", 0) >= 1800 else "status"
    result = subprocess.run(
        ["ssh", "-T", "-oBatchMode=yes", "-oStrictHostKeyChecking=yes",
         "-oConnectTimeout=6", "-oClearAllForwardings=yes", "hopper", "bash", "-s", "--", mode],
        input=script, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        check=True, text=True, timeout=36,
    )
    queue, cache, stats, *extra = [json.loads(line) for line in result.stdout.splitlines()]
    if extra:
        quota = dict(extra[0], at=now)
    if not 0 <= now - quota.get("at", 0) < 3600:
        quota = None
    return dict(queue, **cache, **stats, at=now, quota=quota)


def main():
    os.umask(0o077)
    path = Path(os.environ["XDG_RUNTIME_DIR"]) / "rclone-monitor.json"
    try:
        old = json.loads(path.read_text())
    except (OSError, ValueError):
        old = {}
    now = int(time.time())
    try:
        data = snapshot(old, now, Path(sys.argv[1]).read_text())
        data["available"] = True
    except (subprocess.SubprocessError, ValueError, OSError, TypeError):
        data = dict(old, available=False)
    data.update(provider="google-drive", mount=str(Path.home() / "Cloud"), endpoint="http://127.0.0.1:5572")
    # 不把整个服务历史中的旧错误误报成当前限流。
    if data["available"]:
        pending = data["waiting"] + data["active"]
        alarm = ("full" if data["full"] else "error" if data["errored"] else
                 "rate" if pending and data["retries"] and data["throttled"] else
                 "retry" if pending and data["retries"] >= 3 else "")
        data["alarm"] = alarm
        if alarm and (old.get("alarm") != alarm or now - old.get("notified", 0) >= 21600):
            reason = {"full": "缓存空间不足", "error": "缓存异常",
                      "rate": "上游限流", "retry": "多次重试"}[alarm]
            subprocess.run(["notify-send", "-a", "云盘", "-i", "dialog-warning",
                            "云端写回异常", f"{reason}，{pending} 项尚未确认。请保留缓存。"],
                           check=False, timeout=5)
            data["notified"] = now
        else:
            data["notified"] = old.get("notified", 0)
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(data))
    temp.replace(path)


if __name__ == "__main__":
    main()
