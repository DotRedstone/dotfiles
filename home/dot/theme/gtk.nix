# ---
# Module: GTK Configuration
# Description: Standardizes GTK3/4 behavior and links to Noctalia-generated CSS
# Scope: Home Manager
# ---

{ config, pkgs, lib, customPapirus, ... }: {
  gtk = {
    enable = true;
    
    # [GTK4 Override]
    # Forcing null to prevent pre-packaged themes from overriding custom CSS
    gtk4.theme = lib.mkForce null;

    theme = {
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
      name = "Papirus-Dark"; 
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
  # color-scheme is owned at runtime by the desktop shell (DMS / Noctalia).
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      gtk-theme = "adw-gtk3-dark";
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
