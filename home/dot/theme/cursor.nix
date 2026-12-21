# ---
# Module: Cursor Theme
# Description: Pointer configuration for X11, GTK, and Wayland sessions
# Scope: Home Manager
# ---

{ pkgs, ... }: {
  home.pointerCursor = {
    enable = true;
    gtk.enable = true;
    x11.enable = true;
    package = pkgs.bibata-cursors;
    name = "Bibata-Modern-Classic";
    size = 24;
  };
}
