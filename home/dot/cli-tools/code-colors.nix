# ---
# Module: Code Review Colors
# Description: 为终端代码预览、搜索和差异审查生成共享语义色
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:
let
  cache = "${config.xdg.cacheHome}/warden-code";
  generated = name: config.lib.file.mkOutOfStoreSymlink "${cache}/${name}";
  renderer = pkgs.writeText "warden-code-colors.lua" (
    builtins.readFile ../nixvim/palette.lua + "\n" + builtins.readFile ./code-colors.lua
  );
  sync = pkgs.writeShellScript "warden-code-colors" ''
    set -eu
    mkdir -p "${cache}"
    ${pkgs.neovim-unwrapped}/bin/nvim -u NONE -i NONE -n -l "${renderer}" "$1" "${cache}"
    if [ "$2" = refresh ]; then
      cd "${pkgs.emptyDirectory}"
      ${pkgs.bat}/bin/bat cache --build
    fi
  '';
  # 每次启动读取当前配色，已打开的终端无需重启。用户显式传入的参数仍优先。
  themed = pkg: bin: setup: pkgs.symlinkJoin {
    pname = "warden-${bin}";
    inherit (pkg) version;
    meta.mainProgram = bin;
    paths = lib.unique [ pkg (lib.getMan pkg) ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/${bin}" --run ${lib.escapeShellArg setup}
    '';
  };
in
{
  # 独立渲染输入，避免并发的 Matugen 模板互相读取未完成的文件。
  xdg.configFile."matugen/config.toml".text = lib.mkOrder 1100 ''
    [templates.warden_code]
    input_path = "${../nixvim/colors.lua.template}"
    output_path = "${config.xdg.cacheHome}/warden-code-colors.lua"
    post_hook = "${sync} ${config.xdg.cacheHome}/warden-code-colors.lua refresh"
  '';

  home.activation.wardenCodeColors = lib.hm.dag.entryBetween [ "batCache" ] [ "linkGeneration" ] ''
    run ${sync} "${config.xdg.cacheHome}/nvim_colors.lua" init
  '';

  xdg.configFile."bat/themes/Warden.tmTheme".source = generated "Warden.tmTheme";
  xdg.configFile."yazi/flavors/noctalia.yazi/tmtheme.xml".source = generated "Warden.tmTheme";
  xdg.configFile."opencode/themes/warden.json".source = generated "warden.json";

  programs.fzf.package = themed pkgs.fzf "fzf" ''
    colors="''${XDG_CACHE_HOME:-$HOME/.cache}/warden-code/fzf"
    if [[ -r "$colors" && -z "''${NO_COLOR:-}" ]]; then
      export FZF_DEFAULT_OPTS="''${FZF_DEFAULT_OPTS:-} $(<"$colors")"
    fi
  '';
  home.packages = [
    (themed pkgs.ripgrep "rg" ''
      colors="''${XDG_CACHE_HOME:-$HOME/.cache}/warden-code/ripgreprc"
      if [[ -r "$colors" && -z "''${RIPGREP_CONFIG_PATH+x}" ]]; then
        export RIPGREP_CONFIG_PATH="$colors"
      fi
    '')
    pkgs.delta
    (pkgs.writeShellScriptBin "warden-delta" ''
      config="''${XDG_CACHE_HOME:-$HOME/.cache}/warden-code/delta.gitconfig"
      if [[ -n "''${NO_COLOR:-}" || ! -r "$config" ]]; then exec ${pkgs.coreutils}/bin/cat; fi
      exec ${pkgs.delta}/bin/delta --config "$config" --paging=never --true-color=always "$@"
    '')
  ];
}
