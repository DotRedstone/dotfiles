# ---
# Module: Warden Local File Search
# Description: 为 DMS 文件模式提供只含本地文件名与路径的检索服务。
# Scope: Home Manager
# ---
# Notes:
# - 上游服务在缺少配置时会索引家目录，只发布受限客户端。

{ config, lib, pkgs, ... }:
let
  cfg = config.warden.search;
  valid = path: lib.all
    (name: name != "" && !(lib.hasPrefix "." name))
    (lib.splitString "/" path);
  disjoint = paths: lib.unique paths == paths &&
    lib.all (p: !(lib.any (lib.hasPrefix "${p}/") paths)) paths;
  command = lib.escapeShellArgs [
    "${pkgs.python3}/bin/python3"
    "-I"
    "${./search.py}"
    (lib.getExe pkgs.dux-search)
    config.home.homeDirectory
    (builtins.toJSON cfg.directories)
  ];
  client = pkgs.writeShellScriptBin "dsearch" ''
    exec ${command} client "$@"
  '';
  server = pkgs.writeShellScript "warden-search" ''
    exec ${command} serve
  '';
in {
  options.warden.search = {
    enable = lib.mkEnableOption "Warden 启动器本地文件检索";
    directories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "Study/计算机网络" "Local Notes" ];
      description = "相对家目录的本地目录，禁止隐藏路径、符号链接和跨挂载点访问。";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.directories != [ ] && lib.all valid cfg.directories && disjoint cfg.directories;
        message = "warden.search.directories 必须显式列出互不重叠、非隐藏的本地相对目录。";
      }
      {
        assertion = pkgs.dux-search.version == "2.2.0" && pkgs.stdenv.hostPlatform.system == "x86_64-linux";
        message = "升级 dux-search 或变更平台前请重新验证索引边界与客户端协议。";
      }
    ];
    home.packages = [ client ];
    # 将检索命令绑定到本世代的受限客户端，不依赖图形会话的 PATH。
    systemd.user.services.dms.Service.Environment = [ "WARDEN_DSEARCH=${client}/bin/dsearch" ];
    systemd.user.services.warden-search = {
      Unit = {
        Description = "Warden local filename search for DMS";
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${server}";
        RuntimeDirectory = "warden-search";
        RuntimeDirectoryMode = "0700";
        UMask = "0077";
        Nice = 10;
        CPUQuota = "100%";
        MemoryMax = "256M";
        NoNewPrivileges = true;
        RestrictAddressFamilies = [ "AF_UNIX" ];
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
