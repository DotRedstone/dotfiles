# ---
# Module: Desktop - Portals
# Description: XDG Desktop Portal configuration for Wayland compatibility
# Scope: System
# ---

{ pkgs, lib, ... }: {
  # Niri 也会引入 GNOME 后端，两处须引用同一个包，避免重复注册 D-Bus 服务。
  nixpkgs.overlays = [
    (_: prev: {
      xdg-desktop-portal-gnome = prev.xdg-desktop-portal-gnome.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          cp ${./portal/screencast-style.h} src/screencast-style.h
          substituteInPlace src/screencastdialog.c \
            --replace-fail '#include "screencastwidget.h"' '#include "screencastwidget.h"
          #include "screencast-style.h"' \
            --replace-fail 'gtk_widget_init_template (GTK_WIDGET (dialog));' \
              'gtk_widget_init_template (GTK_WIDGET (dialog));
            warden_bind_screencast_style (dialog->screen_cast_widget);'
          cat ${./portal/screencast.css} >> src/screencastwidget.css
        '';
      });
    })
  ];

  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    extraPortals = [
      pkgs.kdePackages.xdg-desktop-portal-kde
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-gnome
    ];
    config.common = {
      default = lib.mkForce [ "gtk" ];
      "org.freedesktop.impl.portal.FileChooser" = lib.mkForce [ "kde" ];
      "org.freedesktop.impl.portal.ScreenCast" = lib.mkForce [ "gnome" ];
    };
    config.niri = {
      default = lib.mkForce [ "gtk" ];
      "org.freedesktop.impl.portal.FileChooser" = lib.mkForce [ "kde" ];
      "org.freedesktop.impl.portal.ScreenCast" = lib.mkForce [ "gnome" ];
    };
  };

  environment.sessionVariables = {
    GTK_USE_PORTAL = "1";
    QT_USE_PORTAL = "1";
  };
}
