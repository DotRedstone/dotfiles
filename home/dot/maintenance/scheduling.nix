# ---
# Module: Desktop CPU Scheduling
# Description: Relative CPU weights for interactive services and local builds
# Scope: Home Manager
# ---

{ pkgs, ... }:
let
  # 使用 drop-in，保留 Niri 的会话单元和 XDG 自动生成的输入法单元。
  weight = value: {
    text = ''
      [Service]
      CPUWeight=${toString value}
    '';
  };
in
{
  xdg.configFile = {
    "systemd/user/niri.service.d/50-warden-cpu.conf" = weight 300;
    "systemd/user/app-org.fcitx.Fcitx5@autostart.service.d/50-warden-cpu.conf" = weight 300;
    "systemd/user/dms.service.d/50-warden-cpu.conf" = weight 150;
  };

  # scope 保留终端、当前目录和环境。命令运行后不得因非零退出码重跑。
  home.packages = [
    (pkgs.writeShellScriptBin "warden-build" ''
      if [ "$#" -eq 0 ]; then
        echo "用法：warden-build 命令 [参数…]" >&2
        exit 64
      fi
      if ! ${pkgs.systemd}/bin/systemctl --user show -p Version >/dev/null 2>&1; then
        exec "$@"
      fi
      exec ${pkgs.systemd}/bin/systemd-run --user --scope --quiet \
        --slice=app.slice --property=CPUWeight=25 --expand-environment=no -- "$@"
    '')
  ];
}
