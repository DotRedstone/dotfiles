# ---
# Module: QT Configuration
# Description: 为 Qt Widgets 接入 Warden 原生样式与 qtct 动态调色板
# Scope: Home Manager
# ---

{
  config,
  pkgs,
  lib,
  ...
}:

let
  # qtct、会话变量和样式包必须一起切换，避免 QSS 再次接管原生绘制。
  native = true;
  styleName = if native then "Warden" else "Fusion";
  stylePlugin =
    major: qtbase: moc:
    pkgs.runCommandCC "warden-qt${major}-style"
      {
        nativeBuildInputs = [ pkgs.pkg-config ];
        buildInputs = [ qtbase ];
        dontWrapQtApps = true;
      }
      ''
        cp ${./controls/warden.cpp} warden.cpp
        cp ${./controls/warden.json} warden.json
        ${moc} warden.cpp -o warden.moc
        dest="$out/${qtbase.qtPluginPrefix}/styles"
        mkdir -p "$dest"
        c++ -std=c++17 -shared -fPIC -Wall -Wextra -Wl,-z,defs warden.cpp \
          -o "$dest/libwarden.so" $(pkg-config --cflags --libs Qt${major}Widgets)
      '';

  qt5PluginPath = "${config.home.profileDirectory}/${pkgs.qt5.qtbase.qtPluginPrefix}";
  qt6PluginPath = "${config.home.profileDirectory}/${pkgs.qt6.qtbase.qtPluginPrefix}";

  qtctCommon = colorSchemePath: ''
    [Appearance]
    color_scheme_path=${colorSchemePath}
    custom_palette=true
    icon_theme=MonetCraft-Warden
    standard_dialogs=default
    style=${styleName}

    [Fonts]
    fixed="Maple Mono NF,11,-1,5,50,0,0,0,0,0"
    general="Maple Mono NF,11,-1,5,50,0,0,0,0,0"

    [Interface]
    activate_item_on_single_click=1
    buttonbox_layout=0
    cursor_flash_time=1000
    dialog_buttons_have_icons=1
    double_click_interval=400
    gui_effects=@Invalid()
    keyboard_scheme=2
    menus_have_icons=true
    show_shortcuts_in_context_menus=true
    stylesheets=${lib.optionalString (!native) "${./controls/qt.qss}"}
    toolbutton_style=4
    underline_shortcut=1
    wheel_scroll_lines=3
  '';
in
{
  qt = {
    enable = true;
    platformTheme.name = "qt5ct";
    # 原生模式由 qtct 选择插件，显式覆盖会绕过其运行中样式管理。
    style.name = lib.mkIf (!native) "Fusion";
    style.package = lib.mkIf native [
      pkgs.kdePackages.breeze.qt5
      pkgs.kdePackages.breeze
      (stylePlugin "5" pkgs.qt5.qtbase "${pkgs.qt5.qtbase.dev}/bin/moc")
      (stylePlugin "6" pkgs.qt6.qtbase "${pkgs.qt6.qtbase}/libexec/moc")
    ];
  };

  xdg.configFile."qt5ct/qt5ct.conf".text =
    qtctCommon "${config.home.homeDirectory}/.config/qt5ct/colors/noctalia.conf";

  xdg.configFile."qt6ct/qt6ct.conf".text =
    qtctCommon "${config.home.homeDirectory}/.config/qt6ct/colors/noctalia.conf";

  xdg.configFile."environment.d/10-qt-theme.conf".text = ''
    QT_QPA_PLATFORM=wayland;xcb
    QT_QPA_PLATFORMTHEME=qt5ct
    ${lib.optionalString (!native) "QT_STYLE_OVERRIDE=Fusion"}
    QT_WAYLAND_DISABLE_WINDOWDECORATION=1
    QT_PLUGIN_PATH=${qt5PluginPath}:${qt6PluginPath}
  '';
}
