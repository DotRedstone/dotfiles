# ---
# Module: Window Surface Colors
# Description: 监听 DMS 色板，合并各应用的 Niri 窗口底色规则
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:
let
  session = [ "graphical-session.target" ];
  colors = extra: lib.types.addCheck
    (lib.types.attrsOf (lib.types.enum ([ "rail" "list" "background" "editor" "control" "selected" ] ++ extra)))
    (xs: builtins.length (builtins.attrNames xs) <= 6
      && lib.all (key: builtins.match "[0-9a-f]{6}" key != null) (builtins.attrNames xs));
  profiles = pkgs.writeText "warden-surface-colors.json" (builtins.toJSON config.warden.surfaceColors);
in
{
  options.warden.surfaceColors = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      options.dark = lib.mkOption { type = colors [ "title" ]; };
      options.light = lib.mkOption { type = colors [ ]; };
    });
    default = { };
    description = "按应用 ID 声明各模式原始 RGB 到表面颜色角色的映射，每个模式最多六对。";
  };

  config.systemd.user = {
    services.warden-surface-colors = {
      Unit = {
        Description = "Sync application surfaces with DMS colors";
        PartOf = session;
        After = [ "niri.service" ];
      };
      Service = {
        Type = "oneshot";
        Environment = "PATH=${pkgs.systemd}/bin";
        ExecStart = "${pkgs.python3}/bin/python3 ${./surface-colors.py} ${profiles}";
      };
      Install.WantedBy = session;
    };

    paths.warden-surface-colors = {
      Unit = {
        Description = "Watch the DMS color palette for application surfaces";
        PartOf = session;
      };
      Path.PathChanged = "%h/.cache/dms/dms-colors.json";
      Install.WantedBy = session;
    };
  };
}
