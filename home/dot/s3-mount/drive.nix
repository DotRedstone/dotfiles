# ---
# Module: Google Drive Integration
# Description: 提供 Drive 凭据模板及兼容入口，设置 DMS 主挂载
# Scope: Home Manager
# ---

{
  config,
  lib,
  pkgs,
  ...
}:
{
  config = lib.mkIf (config.warden.cloud.backend == "drive") {
    home.packages = [ pkgs.rclone ];
    sops.templates."rclone-gdrive.conf" = {
      mode = "0400";
      content = ''
        [warden-drive]
        type = drive
        scope = drive
        client_id = ${config.sops.placeholder.gdrive_client_id}
        client_secret = ${config.sops.placeholder.gdrive_client_secret}
        root_folder_id = ${config.sops.placeholder.gdrive_root_folder_id}
        # rclone 需要非空 access_token 与过去时间 expiry 以在启动时自动用 refresh_token 换取新令牌。
        token = {"access_token":"expired","token_type":"Bearer","refresh_token":"${config.sops.placeholder.gdrive_refresh_token}","expiry":"2020-01-01T00:00:00Z"}
      '';
    };

    # 只迁移默认连接。保留 DMS 的其他设置、手工连接和已停用的插件。
    home.activation.wardenDriveLayout = lib.hm.dag.entryBetween [ "reloadSystemd" ] [ "linkGeneration" ] ''
      run ${pkgs.python3}/bin/python3 -B - <<'PY'
      import hashlib
      import json
      import os
      from pathlib import Path
      import tempfile

      os.umask(0o077)
      home = Path.home()
      config = home / ".config"
      cloud = home / "Cloud"

      # 旧挂载尚未卸载时禁止向其中写入链接。
      def link_below(root, name, target):
          if root.is_symlink() or root.is_mount():
              return
          path = root / name
          if path.parent.resolve() != path.parent:
              return
          path.parent.mkdir(parents=True, exist_ok=True)
          if not path.is_symlink() and not path.exists():
              path.symlink_to(target, target_is_directory=True)

      link_below(cloud, "gemini-bridge", home / "Share/AI/Gemini/gemini-bridge")
      link_below(cloud, "02_Documents_Competitions/Coursework_Research/OA-DAMOS-Refs",
                 home / "Share/Collaboration/OA-DAMOS-Refs")

      plugin = home / "Projects/dms-plugin-rclone"
      if (plugin / "plugin.json").is_file():
          link_below(config / "dms", "plugins/rclone", plugin)

      def setup_monitor(path):
          if path.is_symlink():
              return
          before = path.read_bytes() if path.exists() else None
          settings = json.loads(before) if before else {}
          item = settings.setdefault("rclone", {"enabled": True})
          if item.get("connection") or item.get("mount") not in (None, "", "~/Cloud", str(cloud)):
              return
          item["mount"] = "~/Share"
          path.parent.mkdir(parents=True, exist_ok=True)
          with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as out:
              out.write(json.dumps(settings, ensure_ascii=False, indent=2).encode())
          tmp = Path(out.name)
          try:
              if (path.read_bytes() if path.exists() else None) == before:
                  tmp.replace(path)
          finally:
              tmp.unlink(missing_ok=True)

      try:
          setup_monitor(config / "dms/plugin_settings.json")
      except (ValueError, AttributeError, OSError):
          print("DMS 插件设置无法安全更新，保留原文件。")

      # 只收回内容完全匹配的本机临时覆盖，避免其 ExecStart 遮挡新版单元。
      legacy = {
          "warden-drive-activity.service.d/95-documents-direct.conf":
              "29fc85e5a6e42c0bc5ca7f0db156823272615285c313c62e4b6f3a23a49e15db",
          "warden-drive-activity.service.d/90-share-monitor.conf":
              "2f60d00a9fa71fb13cd520123132bf4fc684c14d013534657497ecdf4ab5807f",
          "rclone-drive-mount.service.d/90-openlist-retired.conf":
              "7f9dae8bf95c6686aed3de687d37619a148d7bbaa502a7f2c2412c8afe65632d",
      }
      for name, expected in legacy.items():
          path = config / "systemd/user" / name
          if path.is_symlink() or not path.is_file():
              continue
          if hashlib.sha256(path.read_bytes()).hexdigest() != expected:
              print("保留已修改的本机覆盖", path)
              continue
          backup = path.with_suffix(".conf.retired")
          if not backup.exists() and not backup.is_symlink():
              path.rename(backup)
      PY
    '';
  };
}
