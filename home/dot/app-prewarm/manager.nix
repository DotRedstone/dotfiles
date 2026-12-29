# ---
# Module: App Prewarm Manager
# Description: 根据应用清单生成图形会话的一次性预热服务和定时器
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:

let
  inherit (lib) mkOption types;
  cfg = config.programs.appPrewarm;
  session = [ "graphical-session.target" ];

  # 应用提供幂等的启动入口。待命窗口还需支持只撤销未显示的实例。
  jobOptions = {
    description = mkOption { type = types.str; };
    timerDescription = mkOption { type = types.str; };
    start = mkOption { type = types.path; };
  };
  job = types.submodule { options = jobOptions; };
  standbyJob = types.submodule {
    options = jobOptions // {
      stop = mkOption { type = types.path; };
      cache = mkOption { type = types.nullOr job; default = null; };
    };
  };
  app = types.submodule {
    options = {
      enable = lib.mkEnableOption "登录后预热此应用";
      mode = mkOption { type = types.enum [ "prefetch" "daemon" "standby" ]; default = "prefetch"; };
      delay = mkOption { type = types.ints.positive; default = 10; };
      cacheDelay = mkOption { type = types.ints.positive; default = 3; };
      files = mkOption { type = types.listOf (types.strMatching "/nix/store/.+"); default = [ ]; };
      daemon = mkOption { type = types.nullOr job; default = null; };
      standby = mkOption { type = types.nullOr standbyJob; default = null; };
    };
  };

  # 只读显式列出的普通文件，不执行程序、不遍历目录、不锁定页缓存。
  prefetch = name: files: {
    description = "Prefetch files for ${name}";
    timerDescription = "Delay ${name} file prefetch until after login";
    start = pkgs.writeShellScript "warden-${name}-prefetch" ''
      set -eu
      for file in ${lib.escapeShellArgs files}; do
        if [[ ! -f "$file" ]]; then
          echo "Expected a regular file: $file" >&2
          exit 1
        fi
        ${pkgs.coreutils}/bin/head -c 64M -- "$file" >/dev/null
      done
    '';
  };

  jobsFor = name: settings:
    let
      inherit (settings) mode delay;
      primary = if mode == "prefetch" then prefetch name settings.files else settings.${mode};
      cache = if mode == "standby" then primary.cache else null;
      warm = "warden-${name}-prewarm";
      standby = "warden-${name}-standby";
      background = task: seconds: {
        inherit task;
        delay = seconds;
        service = { Nice = 10; TimeoutStartSec = "30s"; };
      };
    in
    if builtins.match "[a-zA-Z0-9][a-zA-Z0-9_-]*" name == null then
      throw "appPrewarm: 无效的应用名 ${name}"
    else if mode == "prefetch" && settings.files == [ ] then
      throw "appPrewarm: ${name} 的 prefetch 模式需要指定 files"
    else if primary == null then
      throw "appPrewarm: ${name} 未提供 ${mode} 启动入口"
    else if cache != null && settings.cacheDelay >= delay then
      throw "appPrewarm: ${name} 的 cacheDelay 必须早于 delay"
    else if mode == "standby" then
      lib.optionalAttrs (cache != null) {
        ${warm} = background cache settings.cacheDelay;
      } // {
        ${standby} = {
          task = primary;
          inherit delay;
          after = lib.optional (cache != null) "${warm}.service";
          service = {
            RemainAfterExit = true;
            # 连发时只补充空位，重启服务会中断正在准备的窗口。
            ExecReload = primary.start;
            ExecStop = primary.stop;
          };
        };
      }
    else {
      ${warm} = if mode == "prefetch" then background primary delay else { task = primary; inherit delay; };
    };

  jobs = lib.concatMapAttrs jobsFor (lib.filterAttrs (_: settings: settings.enable) cfg.apps);
in
{
  options.programs.appPrewarm = {
    enable = lib.mkEnableOption "图形会话应用预热";
    apps = mkOption { type = types.attrsOf app; default = { }; };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services = lib.mapAttrs (_: entry: {
      Unit = {
        Description = entry.task.description;
        PartOf = session;
        After = session ++ (entry.after or [ ]);
      };
      Service = {
        Type = "oneshot";
        ExecStart = entry.task.start;
      } // (entry.service or { });
    }) jobs;

    systemd.user.timers = lib.mapAttrs (_: entry: {
      Unit = {
        Description = entry.task.timerDescription;
        PartOf = session;
      };
      Timer = {
        OnActiveSec = "${toString entry.delay}s";
        AccuracySec = "1s";
      };
      Install.WantedBy = session;
    }) jobs;
  };
}
