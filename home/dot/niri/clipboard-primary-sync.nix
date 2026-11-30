# ---
# Module: Niri Clipboard Primary Sync
# Description: Mirror Wayland CLIPBOARD text to PRIMARY selection for middle-click paste
# Scope: Home Manager
# ---
# Notes:
# - 仅做单向 CLIPBOARD -> PRIMARY 镜像，避免鼠标划选反向覆盖主剪贴板、刷屏 DMS 剪贴板历史或触发 xwayclip 回声。
# - 跳过 CLIPBOARD_STATE != data（含密码管理器 sensitive 标记）、文件复制与非纯文本，避免泄露凭据或干扰截图/文件复制。
# - 写入前与当前 PRIMARY 逐字节比对，内容一致时不抢占 selection owner，保护原窗口的选区高亮不被取消。

{ pkgs, ... }:
let
  syncHandler = pkgs.writeTextFile {
    name = "niri-clipboard-primary-sync";
    destination = "/bin/niri-clipboard-primary-sync";
    executable = true;
    text = ''
      #!${pkgs.python3}/bin/python3
      import os
      import subprocess
      import sys

      WL_PASTE = os.environ.get("NIRI_CLIPBOARD_WL_PASTE", "${pkgs.wl-clipboard}/bin/wl-paste")
      WL_COPY = os.environ.get("NIRI_CLIPBOARD_WL_COPY", "${pkgs.wl-clipboard}/bin/wl-copy")
      MAX_BYTES = 1024 * 1024  # 1 MiB

      PLAIN_TEXT_MIMES = {
          "text/plain;charset=utf-8",
          "text/plain",
          "UTF8_STRING",
          "STRING",
          "TEXT",
      }
      EXCLUDED_MIMES = {
          "x-special/gnome-copied-files",
          "application/vnd.portal.filetransfer",
      }


      def main() -> int:
          if os.environ.get("CLIPBOARD_STATE") != "data":
              return 0

          data = sys.stdin.buffer.read(MAX_BYTES + 1)
          if not data or len(data) > MAX_BYTES or b"\x00" in data:
              return 0

          try:
              types_proc = subprocess.run(
                  [WL_PASTE, "--list-types"],
                  stdout=subprocess.PIPE,
                  stderr=subprocess.DEVNULL,
                  timeout=1,
                  check=False,
              )
          except subprocess.SubprocessError:
              return 0

          if types_proc.returncode != 0:
              return 0

          offered = {
              line.strip()
              for line in types_proc.stdout.decode("utf-8", errors="ignore").splitlines()
              if line.strip()
          }
          if any("passwordmanagerhint" in mime.lower() for mime in offered):
              return 0
          if offered & EXCLUDED_MIMES:
              return 0
          if not (offered & PLAIN_TEXT_MIMES):
              return 0

          try:
              primary_proc = subprocess.run(
                  [WL_PASTE, "--primary", "--no-newline", "--type", "text"],
                  stdout=subprocess.PIPE,
                  stderr=subprocess.DEVNULL,
                  timeout=1,
                  check=False,
              )
              if primary_proc.returncode == 0 and primary_proc.stdout == data:
                  return 0
          except subprocess.SubprocessError:
              pass

          try:
              # 必须重定向 stdout/stderr 到 DEVNULL，避免 wl-copy 后台常驻子进程继承管道导致阻塞。
              subprocess.run(
                  [WL_COPY, "--primary", "--type", "text/plain"],
                  input=data,
                  stdout=subprocess.DEVNULL,
                  stderr=subprocess.DEVNULL,
                  timeout=3,
                  check=False,
              )
          except subprocess.SubprocessError:
              return 0

          return 0


      if __name__ == "__main__":
          raise SystemExit(main())
    '';
  };
in
{
  home.packages = [ syncHandler ];

  systemd.user.services.niri-clipboard-primary-sync = {
    Unit = {
      Description = "Mirror Wayland CLIPBOARD text to PRIMARY selection";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };

    Service = {
      ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --no-newline --type text --watch ${syncHandler}/bin/niri-clipboard-primary-sync";
      Restart = "on-failure";
      RestartSec = 2;
    };

    Install.WantedBy = [ "graphical-session.target" ];
  };
}
