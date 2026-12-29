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
    (xs: builtins.length (builtins.attrNames xs) <= 9
      && lib.all (key: builtins.match "[0-9a-f]{6}" key != null) (builtins.attrNames xs));
  profiles = pkgs.writeText "warden-surface-colors.json" (builtins.toJSON config.warden.surfaceColors);
in
{
  options.warden.surfaceColors = lib.mkOption {
    type = lib.types.attrsOf (lib.types.submodule {
      options.flatOnly = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "只在大块平坦区域采样通过时换色，旧版 Niri 跳过该应用。";
      };
      options.regions = lib.mkOption {
        type = lib.types.attrsOf (lib.types.enum [ "top" "side" "content" ]);
        default = { };
        description = "按原始 RGB 指定横条或正文采样，旧版不对这些颜色逐像素换色。";
      };
      options.dark = lib.mkOption { type = colors [ "title" ]; };
      options.light = lib.mkOption { type = colors [ ]; };
    });
    default = { };
    description = "按应用 ID 声明各模式原始 RGB 到表面颜色角色的映射，每个模式最多九对。";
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
