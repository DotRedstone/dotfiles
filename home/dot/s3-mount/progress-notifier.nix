# ---
# Module: Cloud Mount Progress Notifier
# Description: 为 S3 回退挂载提供本机上传通知和待写回摘要
# Scope: Home Manager
# Notes:
# - Drive 的两份状态快照由 activity.py 统一发布。
# - 只追踪 VFS 上传队列，不影响在线读取/流式播放，也不会因下载刷屏。
# ---

{ config, lib, pkgs, ... }:
let
  prefix = "rclone-s3";
  unit = "${prefix}-mount.service";
  notifyBin = "${pkgs.libnotify}/bin/notify-send";

  notifierScript = pkgs.writeScript "${prefix}-progress-notifier" ''
    #!${pkgs.python3}/bin/python3
    import hashlib
    import http.client
    import json
    from pathlib import Path
    import os
    import subprocess
    import time
    NOTIFY_SEND = "${notifyBin}"
    SYNC_HINT = "string:x-canonical-private-synchronous:rclone-s3-upload"

    def rc_post(endpoint: str) -> dict:
        client = http.client.HTTPConnection("127.0.0.1", 5572, timeout=2)
        try:
            client.request("POST", "/" + endpoint, b"{}", {"Content-Type": "application/json"})
            response = client.getresponse()
            if response.status != 200:
                raise OSError("RC unavailable")
            return json.load(response)
        finally:
            client.close()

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

        state = Path(os.environ["XDG_RUNTIME_DIR"]) / "warden-local-queue.json"
        previous = None
        refreshed = 0

        while True:
            try:
                queue_resp = rc_post("vfs/queue")
                queue = queue_resp.get("queue") or []
            except (http.client.HTTPException, json.JSONDecodeError, OSError):
                time.sleep(3.0)
                continue

            # 向 Dolphin 提供短期匹配信息，快照不保存原始路径。
            names = [item.get("name", "") for item in queue[:4096]]
            if names != previous or (names and time.monotonic() - refreshed >= 8):
                try:
                    hashes = [hashlib.sha256(name.encode()).hexdigest() for name in names if name]
                    temp = state.with_suffix(".tmp")
                    temp.write_text(json.dumps({"at": int(time.time()), "pending": hashes}))
                    temp.replace(state)
                    previous = names
                    refreshed = time.monotonic()
                except OSError:
                    pass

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
                        title = "本机上传结束（有错误）"
                        body = f"检测到 {err_delta} 次错误，请查看挂载日志"
                        icon = "dialog-warning"
                    else:
                        title = "本机上传队列已清空"
                        body = f"本批次 {count} 项。云端写回状态请查看顶栏云盘。"
                        icon = "folder-cloud"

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
lib.mkIf (config.warden.cloud.backend == "s3") {
  systemd.user.services."${prefix}-progress-notifier" = {
    Unit = {
      Description = "Desktop upload progress notifier for ${prefix}-mount";
      After = [
        unit
        "graphical-session.target"
      ];
      BindsTo = [ unit ];
      PartOf = [ unit ];
    };

    Service = {
      Type = "simple";
      UMask = "0077";
      ExecStart = "${notifierScript}";
      Restart = "on-failure";
      RestartSec = "5s";
    };

    Install = {
      WantedBy = [ unit ];
    };
  };
}
