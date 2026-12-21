// GTK 3 不会重新读取 gtk.css 中导入的 Matugen 文件。仅在 Remmina 内跟踪这一份配色。
#include <gtk/gtk.h>

static GtkCssProvider *palette;
static GFileMonitor *monitor;
static gchar *path;
static guint pending;

static gboolean reload_palette(gpointer data) {
    pending = 0;
    GtkCssProvider *next = gtk_css_provider_new();
    if (gtk_css_provider_load_from_path(next, path, NULL)) {
        GdkScreen *screen = gdk_screen_get_default();
        gtk_style_context_add_provider_for_screen(screen, GTK_STYLE_PROVIDER(next),
                                                  GTK_STYLE_PROVIDER_PRIORITY_USER + 1);
        if (palette)
            gtk_style_context_remove_provider_for_screen(screen, GTK_STYLE_PROVIDER(palette));
        g_set_object(&palette, next);
    }
    g_object_unref(next);
    return G_SOURCE_REMOVE;
}

static void changed(GFileMonitor *source, GFile *file, GFile *other,
                    GFileMonitorEvent event, gpointer data) {
    if (pending)
        g_source_remove(pending);
    pending = g_timeout_add(100, reload_palette, NULL);
}

G_MODULE_EXPORT void gtk_module_init(gint *argc, gchar ***argv) {
    path = g_build_filename(g_get_user_config_dir(), "gtk-3.0", "noctalia.css", NULL);
    GFile *file = g_file_new_for_path(path);
    monitor = g_file_monitor_file(file, G_FILE_MONITOR_NONE, NULL, NULL);
    if (monitor)
        g_signal_connect(monitor, "changed", G_CALLBACK(changed), NULL);
    g_object_unref(file);
}
