"""用已安装的 GNOME Portal 模板验证显示器选区，不加载后端代码。"""

import ctypes
import os
import subprocess
import sys
import time
from pathlib import Path
from xml.etree import ElementTree as ET

if (
    os.environ.get("WAYLAND_DISPLAY") != "preview"
    or os.environ.get("DBUS_SESSION_BUS_ADDRESS") != "disabled:"
):
    sys.exit("请通过 check.sh 在独立的 Weston 中运行")

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Adw, Gdk, GdkPixbuf, GLib, Gtk

Adw.init()
# PyGObject 的 __gpointer__ 在控件存活期间有效，测试库仅操作合成控件。
pointer = ctypes.pythonapi.PyCapsule_GetPointer
pointer.argtypes = [ctypes.py_object, ctypes.c_char_p]
pointer.restype = ctypes.c_void_p
bind_style = ctypes.CDLL(str(Path(os.environ["XDG_RUNTIME_DIR"]) / "style.so")).bind_style
bind_style.argtypes = [ctypes.c_void_p]
bind_style.restype = None
Gtk.Settings.get_default().props.gtk_enable_animations = False
OUT = Path("result-preview")
scale = float(sys.argv[4])
display = Gdk.Display.get_default()
monitor = display.get_monitors().get_item(0).get_geometry()
assert (monitor.width, monitor.height) == (int(sys.argv[2]), int(sys.argv[3]))


def resource(name):
    path = "/org/freedesktop/portal/desktop/gnome/screencast" + name
    return subprocess.check_output(["gresource", "extract", sys.argv[1], path], text=True)


def template(name):
    node = ET.fromstring(resource(name + ".ui")).find("template")
    node.tag = "object"
    node.set("class", node.attrib.pop("parent"))
    return node


def fixture():
    dialog = template("dialog")
    dialog.set("id", "dialog")
    widget = template("widget")
    widget.set("id", "screen_cast_widget")
    content = dialog.find(".//object[@class='ScreenCastWidget']/..")
    content.remove(content.find("object"))
    content.append(widget)
    # 只保留 GtkBuilder 的布局和快捷键，去掉后端回调。几何容器不枚举真实屏幕。
    for button in dialog.findall(".//object[@class='GtkButton']"):
        button.remove(button.find("signal"))
    widget.find(".//object[@id='monitor_container']").set("class", "GtkBox")
    labels = {
        "Share Screen": "共享屏幕",
        "_Share": "共享(_S)",
        "_Cancel": "取消(_C)",
        "_Window": "窗口(_W)",
        "_Display": "显示器(_D)",
    }
    for prop in dialog.findall(".//property[@translatable='yes']"):
        prop.text = labels.get(prop.text, prop.text)
    shortcut = dialog.find(".//object[@class='GtkShortcut']")
    assert shortcut.find("property[@name='trigger']").text == "Escape"
    assert shortcut.find("property[@name='action']").text == "action(window.close)"
    root = ET.Element("interface")
    root.append(dialog)
    builder = Gtk.Builder.new_from_string(ET.tostring(root, encoding="unicode"), -1)
    get = builder.get_object
    get("heading").set_label("示例会议请求共享屏幕（离线预览）")
    get("source_type").set_visible_child_name("monitors_page")
    screens = []
    for name, width, height in [("内置显示器", 210, 131), ("外接显示器", 306, 172)]:
        tile = Gtk.ToggleButton(valign=Gtk.Align.CENTER, hexpand=True)
        tile.add_css_class("monitor")
        label = Gtk.Inscription(text=name, xalign=0.5, min_chars=5)
        label.add_css_class("text")
        tile.set_child(label)
        tile.set_size_request(width, height)
        get("monitor_container").append(tile)
        screens.append(tile)
    screens[0].add_css_class("primary")
    assert not get("accept_button").get_sensitive()
    return builder, screens


def settle():
    context = GLib.MainContext.default()
    end = time.monotonic() + 0.16
    while time.monotonic() < end:
        while context.pending():
            context.iteration(False)
        time.sleep(0.005)


def snapshot(window, name):
    w, h = window.get_width(), window.get_height()
    snap = Gtk.Snapshot()
    snap.scale(scale, scale)
    Gtk.WidgetPaintable.new(window).snapshot(snap, w, h)
    texture = window.get_renderer().render_texture(snap.to_node(), None)
    path = OUT / f"{name}-{scale:g}x.png"
    saved = texture.save_to_png(str(path))
    assert saved
    assert (texture.get_width(), texture.get_height()) == (660 * scale, 500 * scale)
    return GdkPixbuf.Pixbuf.new_from_file(str(path))


def measure(image, tile, window):
    # 在主屏上缘垂直采样选框、主屏标记和内容底色，避开圆角及文字。
    ok, box = tile.compute_bounds(window)
    assert ok
    x, y = round(box.get_x() * scale), round(box.get_y() * scale)
    pixels = image.get_pixels()

    def sample(dx, dy):
        i = (y + round(dy * scale)) * image.get_rowstride() + (
            x + round(dx * scale)
        ) * image.get_n_channels()
        return "#" + pixels[i : i + 3].hex()

    return [sample(40, dy) for dy in (1, 6, 25)]


def style(text, priority=Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION):
    css = Gtk.CssProvider()
    errors = []
    css.connect("parsing-error", lambda _, section, error: errors.append(str(error)))
    css.load_from_string(text)
    assert not errors, errors
    Gtk.StyleContext.add_provider_for_display(display, css, priority)
    return css


extra = Path("screencast.css").read_text()
embedded = resource("widget.css")
native = embedded.removesuffix(extra)
assert ".warden-screencast" not in native, "后端含有不同版本或重复追加的样式"
candidate = native + extra
print("CSS:", "embedded" if embedded == candidate else "preview", flush=True)


def remove(*providers):
    for provider in providers:
        Gtk.StyleContext.remove_provider_for_display(display, provider)


def check(mode, background, foreground, accent, selection, on_selection):
    dark = mode == "dark"
    Adw.StyleManager.get_default().set_color_scheme(
        Adw.ColorScheme.FORCE_DARK if dark else Adw.ColorScheme.FORCE_LIGHT
    )
    on_accent = "#35205e" if dark else "#ffffff"
    user = style(
        f"""
        @define-color window_bg_color {background};
        @define-color window_fg_color {foreground};
        @define-color view_bg_color {background};
        @define-color view_fg_color {foreground};
        @define-color accent_bg_color {accent};
        @define-color warden_selection {selection};
        @define-color warden_on_selection {on_selection};
        :root {{ --window-bg-color: {background}; --window-fg-color: {foreground};
                 --accent-bg-color: {accent}; --accent-fg-color: {on_accent}; }}
    """,
        Gtk.STYLE_PROVIDER_PRIORITY_USER,
    )
    colors = style(resource(f"widget-{mode}.css"))
    css = style(native)
    builder, screens = fixture()
    get = builder.get_object
    window = get("dialog")
    widget = get("screen_cast_widget")
    bind_style(pointer(widget.__gpointer__, None))
    window.present()
    get("cancel_button").grab_focus()
    settle()
    screens[0].set_active(True)
    get("accept_button").set_sensitive(True)
    settle()
    before = snapshot(window, mode + "-before")
    remove(css)
    css = style(candidate)
    assert widget.has_css_class("warden-screencast")
    settle()
    after = snapshot(window, mode + "-after")
    assert window.get_focus() == get("cancel_button")
    assert get("accept_button").get_sensitive()
    original = measure(before, screens[0], window)
    updated = measure(after, screens[0], window)
    assert original[:2] == [accent, "#000000"], original
    assert updated == [accent, on_selection, selection], updated
    assert measure(after, screens[1], window)[0] != accent

    # 标题、操作按钮、请求说明和来源切换区必须逐像素保持不变。
    ok, region = get("monitor_container").get_parent().compute_bounds(window)
    assert ok
    limit = int(region.get_y() * scale) * before.get_rowstride()
    assert before.get_pixels()[:limit] == after.get_pixels()[:limit]

    screens[0].add_css_class("keyboard-activating")
    settle()
    active = snapshot(window, mode + "-active")
    ring, stripe, fill = measure(active, screens[0], window)
    assert (ring, stripe) == (accent, on_selection) and fill != selection
    screens[0].remove_css_class("keyboard-activating")

    # 仅改变进程隔离的系统偏好。在同一偏好下对比原生样式和带补丁的资源。
    settings = Gtk.Settings.get_default()
    settings.props.gtk_interface_contrast = Gtk.InterfaceContrast.MORE
    settle()
    assert not widget.has_css_class("warden-screencast")
    high = snapshot(window, mode + "-contrast")
    css.load_from_string(native)
    settle()
    assert high.get_pixels() == snapshot(window, mode + "-native-contrast").get_pixels()
    css.load_from_string(candidate)
    settings.props.gtk_interface_contrast = Gtk.InterfaceContrast.NO_PREFERENCE
    settle()
    assert widget.has_css_class("warden-screencast")
    assert after.get_pixels() == snapshot(window, mode + "-restored").get_pixels()
    screens[0].set_active(False)
    get("accept_button").set_sensitive(False)
    settle()
    empty = snapshot(window, mode + "-empty")
    assert measure(empty, screens[0], window)[1] == foreground
    assert window.get_focus() == get("cancel_button")
    closed = window.activate_action("window.close", None)
    assert closed and not window.get_visible()
    print(
        f"{monitor.width}×{monitor.height} {scale:g}× {mode} {original} -> {updated} GTK normal/more/restore PASS"
    )
    window.destroy()
    remove(css, colors, user)


def check_theme(name, token=""):
    user = style(token, Gtk.STYLE_PROVIDER_PRIORITY_USER)
    colors = style(resource("widget-light.css"))
    css = style(native)
    builder, screens = fixture()
    window = builder.get_object("dialog")
    widget = builder.get_object("screen_cast_widget")
    # RemoteDesktop 复用同一份 CSS，但不绑定 ScreenCast 的样式。
    if name != "shared-widget":
        bind_style(pointer(widget.__gpointer__, None))
    enabled = name == "user-file"
    assert widget.has_css_class("warden-screencast") == enabled
    screens[0].set_active(True)
    builder.get_object("accept_button").set_sensitive(True)
    window.present()
    settle()
    before = snapshot(window, name + "-native")
    css.load_from_string(candidate)
    settle()
    after = snapshot(window, name)
    if enabled:
        assert measure(after, screens[0], window)[1:] == ["#271448", "#eaddff"]
    else:
        assert before.get_pixels() == after.get_pixels()
    print(name, "themed PASS" if enabled else "native PASS")
    window.destroy()
    remove(css, colors, user)


scenario = sys.argv[5]
if scenario == "default":
    check("dark", "#1b1921", "#e8e0ee", "#cdbdff", "#4d3b76", "#ebddff")
    check("light", "#faf7ff", "#201c28", "#675095", "#eaddff", "#271448")
    check_theme("unthemed")
    check_theme("no-foreground", "@define-color warden_selection #abcdef;")
    check_theme("no-background", "@define-color warden_on_selection #123456;")
else:
    manager = Adw.StyleManager.get_for_display(display)
    assert manager.get_high_contrast() == (scenario == "adw-high")
    check_theme(scenario)
    if scenario == "user-file":
        check_theme("shared-widget")
Path(os.environ["XDG_RUNTIME_DIR"], f"pass-{sys.argv[4]}-{scenario}").touch()
