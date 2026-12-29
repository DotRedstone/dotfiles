# ---
# Module: Starship
# Description: 由 DMS 配色，按命令耗时选择计时胶囊样式
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:
let
  timedConfig = "${config.xdg.cacheHome}/warden-starship.toml";
  timedTemplate = pkgs.writeText "starship-duration.toml.template" ''
    ${builtins.readFile ./starship.toml.template}
    ${builtins.readFile ./duration.toml}
  '';
in
{
  programs.starship = {
    enable = true;
    enableFishIntegration = true;

    # 复用 Starship 的毫秒计时和时长格式化，避免在每次提示时再启动脚本。
    package = pkgs.starship.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./duration.patch ];
      env = (old.env or { }) // {
        CARGO_PROFILE_RELEASE_LTO = "false";
        CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";
      };
    });
  };

  # 已经打开的 Fish 持有旧程序的绝对路径。基础模板保持兼容，避免每次重绘都报告未知字段。
  xdg.configFile."matugen/config.toml".text = lib.mkAfter ''
    [templates.warden_starship]
    input_path = "${timedTemplate}"
    output_path = "${timedConfig}"
  '';

  programs.fish.interactiveShellInit = lib.mkBefore ''
    # Home Manager 在 Fish 初始化前就会导出基础模板路径。
    if contains -- "$STARSHIP_CONFIG" "" "${config.xdg.configHome}/starship.toml"; and test -r "${timedConfig}"
        set -gx STARSHIP_CONFIG "${timedConfig}"
    end
  '';
}
