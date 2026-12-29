#pragma once

#include <adwaita.h>

/* ScreenCast 与 RemoteDesktop 复用选区和样式提供器。只标记前者的实例。
 * GTK 独立提供器不会自动同步系统对比度，两个来源任一要求高对比时退出。 */
static void
warden_update_screencast_style (GtkWidget *widget)
{
  GtkInterfaceContrast contrast;
  AdwStyleManager *manager = adw_style_manager_get_for_display (gtk_widget_get_display (widget));
  GtkStyleContext *context = gtk_widget_get_style_context (widget);
  GdkRGBA color;

  g_object_get (gtk_widget_get_settings (widget), "gtk-interface-contrast", &contrast, NULL);
  if (contrast != GTK_INTERFACE_CONTRAST_MORE &&
      !adw_style_manager_get_high_contrast (manager) &&
      gtk_style_context_lookup_color (context, "warden_selection", &color) &&
      gtk_style_context_lookup_color (context, "warden_on_selection", &color))
    gtk_widget_add_css_class (widget, "warden-screencast");
  else
    gtk_widget_remove_css_class (widget, "warden-screencast");
}

static void
warden_bind_screencast_style (GtkWidget *widget)
{
  g_signal_connect_object (gtk_widget_get_settings (widget), "notify::gtk-interface-contrast",
                           G_CALLBACK (warden_update_screencast_style), widget, G_CONNECT_SWAPPED);
  g_signal_connect_object (adw_style_manager_get_for_display (gtk_widget_get_display (widget)),
                           "notify::high-contrast", G_CALLBACK (warden_update_screencast_style),
                           widget, G_CONNECT_SWAPPED);
  warden_update_screencast_style (widget);
}
