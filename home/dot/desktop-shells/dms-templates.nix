# ---
# Module: DMS application templates
# Description: Extend DMS's built-in Matugen targets with Warden-specific applications
# Scope: Home Manager
# ---

{ config, lib, pkgs, ... }:
let
  home = config.home.homeDirectory;
  profile = config.home.profileDirectory;

  # Nix 将模板本身复制到 store，渲染无需依赖检出目录或插件状态。
  template = name: src: target: hook: ''
    [templates.${name}]
    input_path = "${src}"
    output_path = "${home}/${target}"
    ${lib.optionalString (hook != "") "post_hook = ${builtins.toJSON hook}"}
  '';
  render = name: src: target: template name src target "";

  # 每种输入法主题由三个文件组成。保留 classicui 中的圆角主题 ID。
  reloadFcitx = "${pkgs.systemd}/bin/busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadAddonConfig s classicui >/dev/null 2>&1 || true";
  fcitx = name: id: lib.concatMapStrings (file:
    template "fcitx_${lib.replaceStrings [ "-" "." ] [ "_" "_" ] "${name}_${file}"}"
      (../fcitx5/templates + "/dms-${name}/${file}.template")
      ".local/share/fcitx5/themes/${id}/${file}"
      (lib.optionalString (name == "dynamic-rounded-dark" && file == "highlight.svg") reloadFcitx)
  ) [ "theme.conf" "panel.svg" "highlight.svg" ];

  obsidianSync = pkgs.writeShellScript "dms-obsidian-sync" ''
    exec ${pkgs.python3}/bin/python3 ${./sync-obsidian.py}
  '';
in
{
  home.activation.dmsAppThemes = lib.hm.dag.entryAfter [ "linkGeneration" "fcitx5ClassicUiConfig" ] ''
    run ${pkgs.python3}/bin/python3 ${./migrate-themes.py}
  '';

  xdg.configFile."matugen/config.toml".text = lib.concatStringsSep "\n" [
    "[config]"
    (render "starship" ../starship/starship.toml.template ".config/starship.toml")
    (render "zellij" ../zellij/config.kdl.template ".cache/zellij.kdl")
    (render "neovim" ../nixvim/colors.lua.template ".cache/nvim_colors.lua")
    (render "lazygit" ../cli-tools/lazygit-config.yml.template ".cache/lazygit.yml")
    (render "opencode_theme" ../cli-tools/opencode-theme.json.template ".config/opencode/themes/dms.json")
    (render "opencode_tui" ../cli-tools/opencode-tui.json.template ".config/opencode/tui.json")
    (template "chrome_theme_colors" ../chrome/theme/colors.json.template ".cache/chrome-dms-theme/colors.json"
      "${profile}/bin/chrome-theme-injector")
    (template "dolphin_theme" ../dolphin/theme/colors.json.template ".cache/dolphin-dms-theme/colors.json"
      "${profile}/bin/kdeglobals-injector")
    (render "zen_palette" ../zen-browser/colors.css.template ".config/dms/zen-palette.css")
    (render "btop" ./templates/btop.theme ".config/btop/themes/dms.theme")
    (template "cava" ./templates/cava.ini ".config/cava/themes/dms"
      "${pkgs.procps}/bin/pkill -USR2 -x cava || true")
    (render "zathura" ./templates/zathurarc ".config/zathura/dmsrc")
    (render "yazi" ./templates/yazi.toml ".config/yazi/flavors/dms.yazi/flavor.toml")
    (render "telegram" ./templates/telegram.tdesktop-theme ".config/telegram-desktop/themes/dms.tdesktop-theme")
    (render "obs" ./templates/dms.ovt ".config/obs-studio/themes/DMS.ovt")
    (template "obsidian" ./templates/obsidian.css ".cache/dms/obsidian.css" "${obsidianSync}")
    (fcitx "mellow-sync" "dms-mellow-sync")
    (fcitx "mellow-dark-sync" "dms-mellow-dark-sync")
    (fcitx "inflex-sync" "dms-inflex-sync")
    (fcitx "inflex-dark-sync" "dms-inflex-dark-sync")
    (fcitx "dynamic-rounded-light" "fcitx5-dynamic-rounded-light")
    (fcitx "dynamic-rounded-dark" "fcitx5-dynamic-rounded-dark")
  ];
}
