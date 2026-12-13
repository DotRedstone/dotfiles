# ---
# Module: S3 Cloud Mount Progress Notifier
# Description: Poll local rclone RC API and push live upload progress bar desktop notifications
# Scope: Home Manager
# Notes:
# - 仅访问回环 127.0.0.1:5572 的 rclone RC API（vfs/queue + core/stats），不触碰公网或凭据。
# - 只追踪 VFS 上传队列，不影响在线读取/流式播放，也不会因下载刷屏。
# ---

{ pkgs, ... }:
let
  notifyBin = "${pkgs.libnotify}/bin/notify-send";
  rcBaseUrl = "http://127.0.0.1:5572";

  notifierScript = pkgs.writeScript "rclone-s3-progress-notifier" ''
    #!${pkgs.python3}/bin/python3
    import json
    import os
    import subprocess
    import time
    import urllib.error
    import urllib.request

    RC_BASE = "${rcBaseUrl}"
    NOTIFY_SEND = "${notifyBin}"
    SYNC_HINT = "string:x-canonical-private-synchronous:rclone-s3-upload"

    def rc_post(endpoint: str) -> dict:
        req = urllib.request.Request(
            f"{RC_BASE}/{endpoint}",
            data=b"{}",
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=2.0) as resp:
            return json.loads(resp.read().decode("utf-8"))

    def fmt_bytes(num: float) -> str:
        units = ["B", "KiB", "MiB", "GiB", "TiB"]
        val = float(max(num, 0))
        for unit in units:
            if val < 1024.0 or unit == units[-1]:
                return f"{val:.2f} {unit}" if unit in ("GiB", "TiB") else f"{val:.1f} {unit}"
            val /= 1024.0
        return f"{val:.1f} B"

    def fmt_eta(seconds) -> str:
        if seconds is None or seconds < 0:
            return ""
        secs = int(seconds)
        if secs < 60:
            return f"剩余 {secs}s"
        mins, rem = divmod(secs, 60)
        if mins < 60:
            return f"剩余 {mins}m{rem:02d}s"
        hrs, mins = divmod(mins, 60)
        return f"剩余 {hrs}h{mins:02d}m"

    def send_notification(
        title: str,
        body: str,
        *,
        replace_id: int = 0,
        progress: int | None = None,
        icon: str = "folder-cloud",
        transient: bool = False,
        expire_ms: int | None = None,
    ) -> int:
        cmd = [
            NOTIFY_SEND,
            "-a", "云盘",
            "-i", icon,
            "-p",
            "-h", SYNC_HINT,
        ]
        if replace_id > 0:
            cmd += ["-r", str(replace_id)]
        if progress is not None:
            pct = max(0, min(100, int(progress)))
            cmd += ["-h", f"int:value:{pct}"]
        if transient:
            cmd.append("-e")
        if expire_ms is not None:
            cmd += ["-t", str(expire_ms)]
        cmd += [title, body]

        try:
            out = subprocess.check_output(cmd, text=True, timeout=3.0).strip()
            return int(out) if out.isdigit() else replace_id
        except Exception:
            return replace_id

    def match_transfer(queue_item: dict, transferring: list[dict]) -> dict | None:
        qname = queue_item.get("name", "")
        if not qname:
            return None
        for tr in transferring:
            tname = tr.get("name", "")
            if tname == qname or tname.endswith("/" + qname) or qname.endswith("/" + tname):
                return tr
        return None

    def main() -> None:
        nid = 0
        was_active = False
        seen_files: set[str] = set()
        last_signature = ""
        last_error_count = 0

        while True:
            try:
                queue_resp = rc_post("vfs/queue")
                queue = queue_resp.get("queue") or []
            except (urllib.error.URLError, TimeoutError, json.JSONDecodeError, OSError):
                time.sleep(3.0)
                continue

            if not queue:
                if was_active:
                    err_delta = 0
                    try:
                        stats = rc_post("core/stats")
                        cur_errors = int(stats.get("errors", 0) or 0)
                        err_delta = max(0, cur_errors - last_error_count)
                        last_error_count = cur_errors
                    except Exception:
                        pass

                    count = len(seen_files)
                    if err_delta > 0:
                        title = "云盘上传结束（有错误）"
                        body = f"检测到 {err_delta} 次错误，请查看 journalctl --user -u rclone-s3-mount"
                        icon = "dialog-warning"
                    else:
                        title = "云盘上传完成"
                        if count == 1:
                            only_name = os.path.basename(next(iter(seen_files)))
                            body = f"已同步 {only_name}"
                        else:
                            body = f"已完成 {count} 个文件的云端同步"
                        icon = "emblem-default"

                    send_notification(
                        title,
                        body,
                        replace_id=nid,
                        progress=100 if err_delta == 0 else None,
                        icon=icon,
                        transient=False,
                        expire_ms=5000,
                    )
                    nid = 0
                    was_active = False
                    seen_files.clear()
                    last_signature = ""

                time.sleep(2.0)
                continue

            if not was_active:
                try:
                    stats0 = rc_post("core/stats")
                    last_error_count = int(stats0.get("errors", 0) or 0)
                except Exception:
                    pass
                was_active = True

            for item in queue:
                name = item.get("name")
                if name:
                    seen_files.add(name)

            try:
                stats = rc_post("core/stats")
                transferring = stats.get("transferring") or []
            except Exception:
                transferring = []

            uploading_items = [q for q in queue if q.get("uploading")]
            total_size = sum(int(q.get("size", 0) or 0) for q in queue)
            uploaded_bytes = 0
            total_speed = 0.0
            active_etas = []

            for q in queue:
                tr = match_transfer(q, transferring)
                if tr is not None:
                    uploaded_bytes += int(tr.get("bytes", 0) or 0)
                    total_speed += float(tr.get("speed", 0.0) or 0.0)
                    if tr.get("eta") is not None:
                        active_etas.append(tr["eta"])

            if total_size > 0:
                pct = int(min(99, round(uploaded_bytes * 100.0 / total_size)))
            else:
                pct = 0

            primary = uploading_items[0] if uploading_items else queue[0]
            primary_name = os.path.basename(primary.get("name", "文件"))
            extra_count = len(queue) - 1

            if uploading_items:
                speed_str = f"{fmt_bytes(total_speed)}/s" if total_speed > 0 else "计算中..."
                title = f"云盘上传中 · {pct}% ({speed_str})"
                eta_str = fmt_eta(max(active_etas)) if active_etas else ""
                parts = [f"{primary_name}"]
                if extra_count > 0:
                    parts[0] += f" 等 {len(queue)} 个文件"
                detail = f"{fmt_bytes(uploaded_bytes)} / {fmt_bytes(total_size)}"
                if eta_str:
                    detail += f" · {eta_str}"
                parts.append(detail)
                body = "\n".join(parts)
            else:
                title = f"云盘准备上传 ({len(queue)} 个文件)"
                body = f"{primary_name}（等待写回队列...）"
                pct = 0

            sig = f"{title}|{body}|{pct}"
            if sig != last_signature:
                nid = send_notification(
                    title,
                    body,
                    replace_id=nid,
                    progress=pct,
                    icon="folder-cloud",
                    transient=True,
                )
                last_signature = sig

            time.sleep(1.0)

    if __name__ == "__main__":
        main()
  '';
in
{
  systemd.user.services.rclone-s3-progress-notifier = {
    Unit = {
      Description = "Desktop upload progress notifier for rclone-s3-mount";
      After = [
        "rclone-s3-mount.service"
        "graphical-session.target"
      ];
      BindsTo = [ "rclone-s3-mount.service" ];
      PartOf = [ "rclone-s3-mount.service" ];
    };

    Service = {
      Type = "simple";
      ExecStart = "${notifierScript}";
      Restart = "on-failure";
      RestartSec = "5s";
    };

    Install = {
      WantedBy = [ "rclone-s3-mount.service" ];
    };
  };
}
