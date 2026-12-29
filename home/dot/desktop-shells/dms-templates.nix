# ---
# Module: DMS application templates
# Description: 生成 Warden 的 Matugen 应用模板和重载钩子
# Scope: Home Manager
# ---

{ pkgs, config, inputs, ... }:
let
  # 只引用锁定源码中的取色模板，不依赖 Noctalia 可执行程序或会话服务。
  noctaliaAssets = "${inputs.noctalia}/assets";
  homeDir = config.home.homeDirectory;

  # 失焦轮廓使用20% 不透明度的前景色，在浅色和深色表面保留边界。
  niriTemplate = pkgs.runCommand "warden-niri.kdl" { } ''
    substitute ${noctaliaAssets}/templates/niri/niri.kdl "$out" \
      --replace-fail 'inactive-color "{{colors.surface.default.hex}}"' 'inactive-color "{{colors.on_surface.default.hex}}33"'
    cat >> "$out" <<'EOF'

    overview {
        backdrop-color "{{colors.surface_container_highest.default.hex}}"
        workspace-shadow {
            on
            softness 18
            spread 0
            offset x=0 y=4
            color "{{colors.shadow.default.hex}}24"
        }
    }
    EOF
  '';

  # 仅扩展 Matugen 生成的颜色文件，保留用户的 gtk.css 及其导入顺序。
  gtkTemplate = version: pkgs.runCommand "warden-gtk${version}.css" { } ''
    cat ${noctaliaAssets}/templates/gtk/gtk${version}.css \
        ${../theme/controls/gtk.css} \
        ${../theme/controls + "/gtk${version}.css"} > "$out"
  '';

  # Ghostty 主题文件只接受 key=value，不能带段落式元数据。
  ghosttyNoctaliaTemplate = pkgs.writeText "ghostty-noctalia.template" ''
    palette = 0={{dank16term.color0.default.hex}}
    palette = 1={{dank16term.color1.default.hex}}
    palette = 2={{dank16term.color2.default.hex}}
    palette = 3={{dank16term.color3.default.hex}}
    palette = 4={{dank16term.color4.default.hex}}
    palette = 5={{dank16term.color5.default.hex}}
    palette = 6={{dank16term.color6.default.hex}}
    palette = 7={{dank16term.color7.default.hex}}
    palette = 8={{dank16term.color8.default.hex}}
    palette = 9={{dank16term.color9.default.hex}}
    palette = 10={{dank16term.color10.default.hex}}
    palette = 11={{dank16term.color11.default.hex}}
    palette = 12={{dank16term.color12.default.hex}}
    palette = 13={{dank16term.color13.default.hex}}
    palette = 14={{dank16term.color14.default.hex}}
    palette = 15={{dank16term.color15.default.hex}}
    background = {{dank16term.color0.default.hex}}
    foreground = {{colors.on_surface.default.hex}}
    cursor-color = {{colors.primary.default.hex}}
    cursor-text = {{colors.on_primary.default.hex}}
    selection-background = {{colors.primary_container.default.hex}}
    selection-foreground = {{colors.on_primary_container.default.hex}}
  '';
in
{
  xdg.configFile."matugen/config.toml".text = ''
    [config]

    ${builtins.readFile ./user-templates.toml}

    # Noctalia Built-in & Community App Templates Bridge
    [templates.niri_noctalia]
    input_path = "${niriTemplate}"
    output_path = "${homeDir}/.config/niri/noctalia.kdl"

    [templates.gtk3_noctalia]
    input_path = "${gtkTemplate "3"}"
    output_path = "${homeDir}/.config/gtk-3.0/noctalia.css"
    post_hook = "bash '${noctaliaAssets}/templates/gtk/apply.sh' {{ mode }} >/dev/null 2>&1 || true"

    [templates.gtk4_noctalia]
    input_path = "${gtkTemplate "4"}"
    output_path = "${homeDir}/.config/gtk-4.0/noctalia.css"
    post_hook = "bash '${noctaliaAssets}/templates/gtk/apply.sh' {{ mode }} >/dev/null 2>&1 || true"

    [templates.qt5_noctalia]
    input_path = "${noctaliaAssets}/templates/qt/qtct.conf"
    output_path = "${homeDir}/.config/qt5ct/colors/noctalia.conf"

    [templates.qt6_noctalia]
    input_path = "${noctaliaAssets}/templates/qt/qtct.conf"
    output_path = "${homeDir}/.config/qt6ct/colors/noctalia.conf"

    [templates.ghostty_noctalia]
    input_path = "${ghosttyNoctaliaTemplate}"
    output_path = "${homeDir}/.config/ghostty/themes/Noctalia"
    # 只通知已注册重载信号的当前用户进程，兼容 Nix 包装后的进程名。
    post_hook = "${pkgs.procps}/bin/pkill -USR2 -H -u $(id -u) -x 'ghostty|[.]ghostty-wrappe[d]?' || true"

    [templates.warden_wiremix]
    input_path = "${../cli-tools/wiremix.toml.template}"
    output_path = "${config.xdg.cacheHome}/warden-wiremix.toml"

    [templates.warden_isd]
    input_path = "${../cli-tools/isd.yaml.template}"
    output_path = "${config.xdg.cacheHome}/warden-isd.yaml"

    [templates.warden_lazydocker]
    input_path = "${../cli-tools/lazydocker.yml.template}"
    output_path = "${config.xdg.cacheHome}/warden-lazydocker.yml"

    [templates.btop_noctalia]
    input_path = "${noctaliaAssets}/templates/btop/btop.theme"
    output_path = "${homeDir}/.config/btop/themes/noctalia.theme"

    [templates.cava_noctalia]
    input_path = "${noctaliaAssets}/templates/cava/cava.ini"
    output_path = "${homeDir}/.config/cava/themes/noctalia"
    post_hook = "pkill -USR2 cava >/dev/null 2>&1 || true"

    [templates.telegram_noctalia]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/telegram/telegram.tdesktop-theme"
    output_path = "${homeDir}/.config/telegram-desktop/themes/noctalia.tdesktop-theme"

    [templates.obs_noctalia]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/obs/matugen.obt"
    output_path = "${homeDir}/.config/obs-studio/themes/matugen.obt"

    [templates.zathura_noctalia]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/zathura/zathurarc"
    output_path = "${homeDir}/.config/zathura/noctaliarc"

    [templates.yazi_noctalia]
    input_path = "${homeDir}/.cache/dms/templates/yazi.toml"
    output_path = "${homeDir}/.config/yazi/flavors/noctalia.yazi/flavor.toml"

    [templates.zen_browser_chrome]
    input_path = "${../zen-browser/colors.css.template}"
    output_path = "${homeDir}/.cache/noctalia/zen-browser/zen-userChrome.css"

    [templates.zen_browser_content]
    input_path = "${homeDir}/.local/state/noctalia/community-templates/zen-browser/zen-userContent.css"
    output_path = "${homeDir}/.cache/noctalia/zen-browser/zen-userContent.css"
    post_hook = "'${homeDir}/.local/libexec/zen-sync-content' && bash '${homeDir}/.local/state/noctalia/community-templates/zen-browser/apply.sh'"
  '';
}
