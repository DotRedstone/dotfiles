# ---
# Module: Theme Assets
# Description: Icon sets, cursor packages, and theming engines
# Scope: Home Manager
# ---

{ pkgs, ... }:

let
  # 为复用通用图标的入口提供独立键名，保留上游动作、翻译和分类。
  desktopIcon = package: name: original:
    pkgs.runCommand "${name}-icon.desktop" { } ''
      substitute ${package}/share/applications/${name}.desktop "$out" \
        --replace-fail 'Icon=${original}' 'Icon=${name}'
    '';
  customPapirus = pkgs.papirus-icon-theme.override {
    color = "brown";
  };
in
{
  # 强绑定让 sans-serif 与 monospace 的西文/符号先命中 Maple，中文缺字再回退到 FZYJHK B。
  xdg.configFile."fontconfig/conf.d/60-maple-mono-cjk.conf".text = ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "fonts.dtd">
    <fontconfig>
      <alias binding="strong">
        <family>sans-serif</family>
        <prefer><family>Maple Mono NF</family></prefer>
      </alias>
      <alias binding="strong">
        <family>monospace</family>
        <prefer><family>Maple Mono NF</family></prefer>
      </alias>
      <alias binding="strong">
        <family>Noto Sans</family>
        <prefer><family>Maple Mono NF</family></prefer>
      </alias>
      <match target="pattern">
        <test qual="any" name="family">
          <string>Maple Mono NF</string>
        </test>
        <edit name="family" mode="append" binding="strong">
          <string>FZYJHK B</string>
        </edit>
      </match>
    </fontconfig>
  '';

  xdg.dataFile = {
    "applications/qt5ct.desktop".source = desktopIcon pkgs.libsForQt5.qt5ct "qt5ct" "preferences-desktop-theme";
    "applications/qt6ct.desktop".source = desktopIcon pkgs.qt6Packages.qt6ct "qt6ct" "preferences-desktop-theme";
    "applications/kbd-layout-viewer5.desktop".source =
      desktopIcon pkgs.qt6Packages.fcitx5-configtool "kbd-layout-viewer5" "input-keyboard";
  };

  home.packages = with pkgs; [
    # 与 NixOS 的 documentation 模块保持相同的入口属性。
    (makeDesktopItem {
      name = "nixos-manual";
      desktopName = "NixOS Manual";
      genericName = "System Manual";
      comment = "View NixOS documentation in a web browser";
      icon = "nixos-manual";
      exec = "nixos-help";
      categories = [ "System" ];
    })
    customPapirus
    # 用户目录的取色主题优先，未安装本地资源时沿用 Papirus。
    (runCommand "warden-icon-fallback" { } ''
      fallback="$out/share/icons/hicolor/scalable/apps"
      mkdir -p "$fallback"
      papirus=${customPapirus}/share/icons/Papirus/48x48
      ln -s "$papirus/apps/firefox.svg" "$fallback/camoufox-manager.svg"
      ln -s "$papirus/devices/input-mouse.svg" "$fallback/autoclicker.svg"
      ln -s "$papirus/devices/input-keyboard.svg" "$fallback/kbd-layout-viewer5.svg"
      ln -s "$papirus/apps/nix-snowflake.svg" "$fallback/nixos-manual.svg"
      for app in qt5ct qt6ct; do
        ln -s "$papirus/apps/preferences-desktop-theme.svg" "$fallback/$app.svg"
      done
      # 仅提供继承入口。同名 Papirus 目录会让 GTK 反复加载整套图标。
      icons="$out/share/icons"
      mkdir -p "$icons/MonetCraft-Warden"
      printf '%s\n' '[Icon Theme]' 'Name=MonetCraft-Warden' 'Directories=' \
        'Inherits=MonetCraft-Fallback-Dark,hicolor' > "$icons/MonetCraft-Warden/index.theme"

      for mode in Light Dark; do
        target="$icons/MonetCraft-Fallback-$mode"
        sources=( "${customPapirus}/share/icons/Papirus-$mode" )
        if [ "$mode" = Dark ]; then
          sources+=( "${kdePackages.breeze-icons}/share/icons/breeze-dark" )
        fi
        sources+=( "${kdePackages.breeze-icons}/share/icons/breeze" )
        ${python3}/bin/python3 ${./icon-fallback.py} "$target" "''${sources[@]}"
        ${lib.getBin gtk4}/bin/gtk4-update-icon-cache -f "$target"
      done
    '')
    hicolor-icon-theme
    bibata-cursors
    adw-gtk3
    libsForQt5.qt5ct
    qt6Packages.qt6ct
    matugen
  ];

  # [Module Injection]
  # Allows other theme modules to reference the overridden icon package
  _module.args.customPapirus = customPapirus;
}
