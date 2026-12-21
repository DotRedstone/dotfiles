# ---
# Module: GTK Configuration
# Description: 配置 GTK 字体和控件，将 GTK 3 主题切换交给 DMS
# Scope: Home Manager
# ---

{ config, pkgs, lib, customPapirus, ... }: {
  gtk = {
    enable = true;
    
    # [GTK4 Override]
    # Forcing null to prevent pre-packaged themes from overriding custom CSS
    gtk4.theme = lib.mkForce null;

    # 通用 theme 还会写入 GTK 3 settings.ini 和 dconf，覆盖 DMS 选定的明暗变体。
    gtk2.theme = {
      name = "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };

    gtk3.extraConfig = {
      gtk-xft-antialias = 1;
      gtk-xft-hinting = 1;
      gtk-xft-hintstyle = "hintslight";
      gtk-xft-rgba = "rgb";
      gtk-enable-primary-paste = 1;
    };

    gtk4.extraConfig = {
      gtk-xft-antialias = 1;
      gtk-xft-hinting = 1;
      gtk-xft-hintstyle = "hintslight";
      gtk-xft-rgba = "rgb";
      gtk-enable-primary-paste = 1;
    };

    iconTheme = { 
      name = "MonetCraft-Warden";
      package = customPapirus; 
    };

    cursorTheme = { 
      name = "Bibata-Modern-Classic"; 
      package = pkgs.bibata-cursors; 
      size = 24; 
    };

    font = {
      name = "Maple Mono NF";
      size = 11;
    };
  };


  # [Interface Preference]
  # gtk-theme 和 color-scheme 由 DMS 在运行时管理。
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      font-name = "Maple Mono NF 11";
      document-font-name = "Maple Mono NF 11";
      monospace-font-name = "Maple Mono NF 11";
      font-antialiasing = "rgba";
      font-hinting = "slight";
      # 覆盖 GNOME 51+ gsettings-desktop-schemas 默认禁用中键粘贴的行为
      gtk-enable-primary-paste = true;
    };
  };
}
