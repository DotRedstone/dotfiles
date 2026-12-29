"""用独立的 Matugen 配置和虚拟显示器检查 GTK 3/4、Qt 5/6 公共控件。"""

import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
import tomllib
from pathlib import Path

CONTROLS = Path(__file__).resolve().parents[1] / "home/dot/theme/controls"


def contrast_ratio(first, second):
    def luminance(rgb):
        def linear(v):
            return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

        r, g, b = map(linear, rgb[:3])
        return 0.2126 * r + 0.7152 * g + 0.0722 * b

    a, b = sorted((luminance(first), luminance(second)))
    return (b + 0.05) / (a + 0.05)


def gtk_stylesheet(version):
    # 增强对比时只挂载显式设置偏好的 provider，避免 GTK 自动加载普通版叠在下面。
    if version == 4 and os.environ.get("WARDEN_HIGH_CONTRAST") == "1":
        return "contrast.css"
    return "gtk.css"


def prepare(root, controls, qt_template, mode, env):
    # 仅取上游静态模板路径，禁止在真实桌面执行 Matugen 的应用重载钩子。
    config = ["[config]"]

    def template(name, source, target):
        config.extend(
            [
                f"[templates.{name}]",
                f"input_path={json.dumps(str(source))}",
                f"output_path={json.dumps(str(target))}",
            ]
        )

    for version in (3, 4):
        folder = root / f"gtk-{version}.0"
        folder.mkdir()
        name = f"gtk{version}.css"
        base = qt_template.parent.parent / "gtk" / name
        source = root / name
        source.write_text(
            base.read_text() + (controls / "gtk.css").read_text() + (controls / name).read_text()
        )
        template(f"gtk{version}", source, folder / "noctalia.css")
        (folder / "noctalia-extensions.css").touch()
        (folder / gtk_stylesheet(version)).write_text('@import url("noctalia.css");\n')
        font_size = 16 if env.get("WARDEN_TEST_LARGE") == "1" else 11
        (folder / "settings.ini").write_text(
            f"[Settings]\ngtk-enable-animations=0\ngtk-font-name=Inter {font_size}\n"
        )

    palette = root / "palette.conf"
    template("qt", qt_template, palette)
    style = env["WARDEN_TEST_STYLE"]
    qss = controls / "qt.qss" if style == "Fusion" else ""
    for name in ("qt5ct", "qt6ct"):
        folder = root / name
        folder.mkdir()
        (folder / f"{name}.conf").write_text(
            f"[Appearance]\nstyle={style}\ncustom_palette=true\ncolor_scheme_path={palette}\n"
            '[Fonts]\ngeneral="Inter,11,-1,5,50,0,0,0,0,0"\n'
            f"[Interface]\nstylesheets={qss}\n"
        )
    path = root / "matugen.toml"
    path.write_text("\n".join(config) + "\n")
    subprocess.run(
        ["matugen", "-q", "-c", path, "-m", mode, "color", "hex", "#7859ab"], check=True, env=env
    )


def gtk(version, output, width):
    import gi

    gi.require_version("Gtk", f"{version}.0")
    from gi.repository import GLib, Gtk
    from PIL import ImageGrab

    ready = Gtk.init_check()
    if not (ready[0] if isinstance(ready, tuple) else ready):
        raise RuntimeError("GTK 无法连接虚拟显示器")
    errors = []
    css = Gtk.CssProvider()
    css.connect("parsing-error", lambda _, section, error: errors.append(str(error)))
    css.load_from_path(str(Path.home() / f"gtk-{version}.0" / gtk_stylesheet(version)))
    assert not errors, errors
    if version == 4 and os.environ.get("WARDEN_HIGH_CONTRAST") == "1":
        from gi.repository import Gdk

        css.set_property("prefers-contrast", Gtk.InterfaceContrast.MORE)
        css.set_property("prefers-reduced-motion", Gtk.ReducedMotion.REDUCE)
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1
        )

    def add(box, child):
        if version == 3:
            box.add(child)
        else:
            box.append(child)
        return child

    def style(widget, name):
        if version == 3:
            widget.get_style_context().add_class(name)
        else:
            widget.add_css_class(name)

    def flush():
        until = time.monotonic() + 0.18
        while time.monotonic() < until:
            GLib.MainContext.default().iteration(False)
            time.sleep(0.002)

    window = Gtk.Window()
    window.set_decorated(False)
    window.set_default_size(width, -1)
    page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
    for side in ("top", "bottom", "start", "end"):
        getattr(page, "set_margin_" + side)(16)
    if version == 3:
        window.add(page)
    else:
        window.set_child(page)

    toolbar = add(page, Gtk.Box(spacing=6))
    style(toolbar, "toolbar")
    for label in ("New", "Open", "Save"):
        tool = add(toolbar, Gtk.Button(label=label))
        style(tool, "flat")
    notebook = add(page, Gtk.Notebook())
    for label in ("General", "Display", "Advanced"):
        notebook.append_page(Gtk.Box(), Gtk.Label(label=label))
    row = add(page, Gtk.Box(spacing=10))
    action = add(row, Gtk.Button(label="Apply"))
    toggle = add(row, Gtk.ToggleButton(label="Preview"))
    toggle.set_active(True)
    add(row, Gtk.Button(label="Disabled")).set_sensitive(False)
    danger = add(row, Gtk.Button(label="Delete"))
    style(danger, "destructive-action")
    fields = add(page, Gtk.Box(spacing=10))
    entry = add(fields, Gtk.Entry())
    entry.set_text("Workspace")
    entry.set_hexpand(True)
    choices = ["Automatic", "Manual"]
    if version == 3:
        combo = add(fields, Gtk.ComboBoxText())
        for name in choices:
            combo.append_text(name)
        combo.set_active(0)
    else:
        combo = add(fields, Gtk.DropDown.new_from_strings(choices))
    spin = add(fields, Gtk.SpinButton.new_with_range(0, 100, 1))
    spin.set_value(42)
    split = add(page, Gtk.Paned(orientation=Gtk.Orientation.HORIZONTAL))
    split.set_position(206)
    items = Gtk.ListBox()
    for label in ("Connected devices", "Notifications", "Privacy"):
        add(items, Gtk.Label(label=label, xalign=0))
    items.select_row(items.get_row_at_index(1))
    if version == 3:
        data = Gtk.TreeStore(str, str)
        parent = data.append(None, ["Display", "Active"])
        data.append(parent, ["Local", "Ready"])
        view = Gtk.TreeView(model=data)
        for index, title in enumerate(("Name", "Status")):
            view.append_column(Gtk.TreeViewColumn(title, Gtk.CellRendererText(), text=index))
        view.expand_all()
        view.get_selection().select_path(Gtk.TreePath.new_first())
        split.add1(items)
        split.add2(view)
    else:
        data = Gtk.StringList.new(["Display", "Audio"])
        view = Gtk.ColumnView(model=Gtk.SingleSelection(model=data))
        factory = Gtk.SignalListItemFactory()
        factory.connect("setup", lambda _, item: item.set_child(Gtk.Label(xalign=0)))
        factory.connect(
            "bind", lambda _, item: item.get_child().set_text(item.get_item().get_string())
        )
        view.append_column(Gtk.ColumnViewColumn(title="Name", factory=factory, expand=True))
        split.set_start_child(items)
        split.set_end_child(view)
    editor = add(page, Gtk.TextView())
    editor.get_buffer().set_text("Notes\nShared controls")
    progress = add(page, Gtk.ProgressBar())
    progress.set_fraction(0.65)
    if version == 3:
        window.show_all()
    window.present()
    window.set_focus_visible(True)
    action.grab_focus()
    flush()

    def size(widget):
        if version == 3:
            return widget.get_allocated_width(), widget.get_allocated_height()
        return widget.get_width(), widget.get_height()

    scale = window.get_scale_factor()
    bounds = (0, 0, *(side * scale for side in size(window)))
    ImageGrab.grab(bbox=bounds, xdisplay=os.environ["DISPLAY"]).save(output)
    danger.grab_focus()
    flush()
    assert window.get_focus() == danger
    ImageGrab.grab(bbox=bounds, xdisplay=os.environ["DISPLAY"]).save(
        output.with_name(output.stem + "-danger.png")
    )
    action.grab_focus()
    flush()
    before = size(action)
    action.set_state_flags(Gtk.StateFlags.ACTIVE, False)
    notebook.set_current_page(1)
    spin.spin(Gtk.SpinType.STEP_FORWARD, 1)
    if version == 3:
        combo.set_active(1)
        assert combo.get_active() == 1
    else:
        combo.set_selected(1)
        assert combo.get_selected() == 1
    flush()
    assert spin.get_value_as_int() == 43 and notebook.get_current_page() == 1
    assert before == size(action)
    assert items.get_selected_row().get_index() == 1
    entry.grab_focus()
    entry.select_region(0, 4)
    assert entry.get_selection_bounds() == (0, 4)
    assert size(entry)[0] > 0 and size(combo)[0] > 0
    calendar = Gtk.Calendar()
    frame = Gtk.Frame(label="Calendar")
    if version == 3:
        frame.add(calendar)
        calendar.select_month(0, 2026)
        calendar.select_day(9)
        assert calendar.get_date()[2] == 9
    else:
        frame.set_child(calendar)
        calendar.set_date(GLib.DateTime.new_local(2026, 1, 9, 12, 0, 0))
        assert calendar.get_date().get_day_of_month() == 9
    expander = add(page, Gtk.Expander(label="Schedule"))
    if version == 3:
        expander.add(frame)
        window.show_all()
    else:
        expander.set_child(frame)
    expander.set_expanded(True)
    flush()
    assert calendar.get_mapped() and size(calendar)[1] > 0
    expander.set_expanded(False)
    flush()
    assert not calendar.get_mapped()
    # 键盘聚焦普通滑块时，除轨道和手柄外还应出现贯穿控件的强调色焦点环。
    slider = add(page, Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 100, 1))
    slider.set_draw_value(False)
    slider.set_value(38)
    slider.set_visible(True)
    action.grab_focus()
    flush()
    bounds = (0, 0, *(side * scale for side in size(window)))
    before = ImageGrab.grab(bbox=bounds, xdisplay=os.environ["DISPLAY"])
    slider.grab_focus()
    flush()
    assert window.get_focus() == slider
    after = ImageGrab.grab(bbox=bounds, xdisplay=os.environ["DISPLAY"])
    after.save(output.with_name(output.stem + "-slider.png"))
    css_text = (Path.home() / f"gtk-{version}.0/noctalia.css").read_text()
    accent = css_text.split("@define-color accent_bg_color #", 1)[1][:6]
    ink = tuple(bytes.fromhex(accent))
    added = sum(
        a == ink and b != ink
        for a, b in zip(after.get_flattened_data(), before.get_flattened_data())
    )
    if version == 4 and os.environ.get("WARDEN_HIGH_CONTRAST") == "1":
        assert added < after.width * scale, ("高对比焦点环被强调色覆盖", added)
    else:
        assert added > 2 * after.width * scale, ("滑块焦点环不清晰", added)

    # 复用确认框操作区的节点结构，单独检查危险按钮的焦点和圆角。
    responses = add(page, Gtk.Box(spacing=10))
    style(responses, "dialog-action-area")
    cancel = add(responses, Gtk.Button(label="取消 Cancel"))
    delete = add(responses, Gtk.Button(label="删除 Delete"))
    style(delete, "destructive-action")
    if version == 3:
        responses.show_all()
    cancel.grab_focus()
    flush()
    bounds = (0, 0, *(side * scale for side in size(window)))
    before = ImageGrab.grab(bbox=bounds, xdisplay=os.environ["DISPLAY"])
    assert window.child_focus(Gtk.DirectionType.TAB_FORWARD)
    flush()
    assert window.get_focus() == delete
    after = ImageGrab.grab(bbox=bounds, xdisplay=os.environ["DISPLAY"])
    after.save(output.with_name(output.stem + "-confirm.png"))
    if version == 3:
        left, top = delete.translate_coordinates(window, 0, 0)
    else:
        ok, rect = delete.compute_bounds(window)
        assert ok
        left, top = rect.get_x(), rect.get_y()
    x, y = round(left * scale), round(top * scale)
    corner = (x, y, x + 4 * scale, y + 4 * scale)
    assert before.crop(corner) == after.crop(corner), "焦点环溢出确认按钮圆角"

    def sample(offset):
        return tuple(v / 255 for v in after.getpixel((x + 26 * scale, y + offset * scale)))

    ratio = contrast_ratio(sample(1), sample(5))
    assert ratio >= 3, ("危险操作焦点过淡", ratio)
    window.destroy()


def qt(version, output, controls, width):
    from importlib import import_module

    widgets = import_module(f"PyQt{version}.QtWidgets")
    core = import_module(f"PyQt{version}.QtCore")
    test = import_module(f"PyQt{version}.QtTest").QTest
    app = widgets.QApplication(["test-toolkit"])
    style = os.environ["WARDEN_TEST_STYLE"]
    # qtct 在事件循环启动后才会挂载样式表。
    test.qWait(200)
    if style == "Fusion":
        assert app.styleSheet().strip() == (controls / "qt.qss").read_text().strip(), (
            "qtct 未加载 QSS"
        )
    else:
        assert not app.styleSheet(), "原生样式意外叠加 QSS"
        assert app.style().objectName().lower() == f"qt{version}ct-style"
        assert app.style().baseStyle().objectName().lower() == style.lower()
        if style == "Warden":
            if profile := os.environ.get("WARDEN_TEST_PROFILE"):
                plugins = list(Path(profile).glob(f"lib/qt-{version}*/plugins/styles/libwarden.so"))
                assert len(plugins) == 1
                loaded = Path("/proc/self/maps").read_text()
                assert str(plugins[0].resolve()) in loaded, "Qt 加载的 Warden 插件与候选版本不同"
            assert app.style().baseStyle().baseStyle().objectName().lower() == "breeze", (
                "未加载 Breeze"
            )
    # 确认 Qt 5 和 Qt 6 都经由 Warden 会话使用的 qt5ct 别名加载临时调色板。
    colors = (Path.home() / "palette.conf").read_text().split("active_colors=", 1)[1]
    assert app.palette().window().color().name() == colors.split(",")[10].strip().lower()
    if os.environ.get("WARDEN_TEST_LARGE") == "1":
        font = app.font()
        font.setPointSize(16)
        app.setFont(font)
    contrast = os.environ.get("WARDEN_HIGH_CONTRAST") == "1"
    reduced = os.environ.get("WARDEN_REDUCED_MOTION") == "1"
    if style == "Warden" and reduced:
        assert app.style().styleHint(widgets.QStyle.StyleHint.SH_Widget_Animate) == 0
    if style == "Warden" and contrast:
        assert app.palette().highlight().color() == app.palette().text().color()
        assert app.palette().highlightedText().color() == app.palette().base().color()
    window = widgets.QWidget()
    window.setMinimumWidth(width)
    column = widgets.QVBoxLayout(window)
    column.setContentsMargins(16, 16, 16, 16)
    column.setSpacing(12)
    toolbar = widgets.QToolBar()
    column.addWidget(toolbar)
    for label in ("New", "Open", "Save"):
        toolbar.addAction(label)
    tool = widgets.QToolButton()
    tool.setText("More")
    tool.setPopupMode(widgets.QToolButton.ToolButtonPopupMode.MenuButtonPopup)
    menu = widgets.QMenu(tool)
    menu.addAction("Options")
    tool.setMenu(menu)
    toolbar.addWidget(tool)
    tabs = widgets.QTabBar()
    for label in ("General", "Display", "Advanced"):
        tabs.addTab(label)
    column.addWidget(tabs)
    row = widgets.QHBoxLayout()
    column.addLayout(row)
    action = widgets.QPushButton("Apply")
    toggle = widgets.QPushButton("Preview")
    toggle.setCheckable(True)
    toggle.setChecked(True)
    disabled = widgets.QPushButton("Disabled")
    disabled.setEnabled(False)
    for button in (action, toggle, disabled):
        row.addWidget(button)
    fields = widgets.QHBoxLayout()
    column.addLayout(fields)
    combo = widgets.QComboBox()
    combo.addItems(["Automatic", "Manual"])
    spin = widgets.QSpinBox()
    spin.setValue(42)
    entry = widgets.QLineEdit("Workspace")
    for field in (entry, combo, spin):
        fields.addWidget(field)
    choices = widgets.QHBoxLayout()
    column.addLayout(choices)
    check = widgets.QCheckBox("Sync")
    check.setChecked(True)
    partial = widgets.QCheckBox("Mixed")
    partial.setCheckState(core.Qt.CheckState.PartiallyChecked)
    radio = widgets.QRadioButton("Auto")
    radio.setChecked(True)
    slider = widgets.QSlider(core.Qt.Orientation.Horizontal)
    slider.setValue(38)
    for item in (check, partial, radio, slider):
        choices.addWidget(item)
    split = widgets.QSplitter()
    column.addWidget(split)
    tree = widgets.QTreeWidget()
    tree.setHeaderLabels(["Project"])
    parent = widgets.QTreeWidgetItem(tree, ["Devices"])
    widgets.QTreeWidgetItem(parent, ["Local"])
    parent.setExpanded(True)
    table = widgets.QTableWidget(2, 2)
    table.setHorizontalHeaderLabels(["Name", "Status"])
    table.verticalHeader().hide()
    for i, values in enumerate((("Display", "Active"), ("Audio", "Ready"))):
        for j, text in enumerate(values):
            table.setItem(i, j, widgets.QTableWidgetItem(text))
    table.selectRow(1)
    for view in (tree, table):
        split.addWidget(view)
    split.setFixedHeight(
        max(122, table.horizontalHeader().sizeHint().height() + 2 * table.rowHeight(0) + 24)
    )
    editor = widgets.QPlainTextEdit("Notes\nShared controls")
    editor.setFixedHeight(max(70, editor.fontMetrics().lineSpacing() * 2 + 22))
    column.addWidget(editor)
    progress = widgets.QProgressBar()
    progress.setValue(65)
    column.addWidget(progress)
    window.show()
    window.activateWindow()
    action.setFocus()
    test.qWait(150)
    app.processEvents()
    if not window.grab().save(str(output)):
        raise RuntimeError(f"无法保存 {output}")
    left = core.Qt.MouseButton.LeftButton
    # 快速跨过按钮时，正在播放的过渡不能改变几何或妨碍按压。
    original = action.size()
    for target in (action, toggle, action):
        test.mouseMove(target, target.rect().center())
        test.qWait(20)
    test.mousePress(action, left)
    assert action.isDown() and action.size() == original
    test.mouseRelease(action, left)
    assert not action.isDown()
    original = check.size()
    test.mouseClick(check, left, pos=core.QPoint(10, check.height() // 2))
    assert not check.isChecked() and check.size() == original
    assert partial.checkState() == core.Qt.CheckState.PartiallyChecked
    test.keyClick(slider, core.Qt.Key.Key_Right)
    assert slider.value() == 39
    test.mouseClick(tabs, left, pos=tabs.tabRect(1).center())
    assert tabs.currentIndex() == 1
    test.mouseClick(toggle, left)
    assert not toggle.isChecked()
    # 复用样式公布的点击区域，不假定箭头一定在右边或按上下排列。
    cc, sc = widgets.QStyle.ComplexControl, widgets.QStyle.SubControl
    if style == "Warden":
        # 在整窗采样，单独抓取指示器会漏掉 Breeze 叠加的焦点色。
        spin.setFocus()
        se = widgets.QStyle.SubElement
        for choice in (check, partial, radio):
            test.keyClick(window.focusWidget(), core.Qt.Key.Key_Tab)
            test.qWait(180)
            assert choice.hasFocus()
            option = widgets.QStyleOptionButton()
            choice.initStyleOption(option)
            part = se.SE_RadioButtonIndicator if choice is radio else se.SE_CheckBoxIndicator
            rect = choice.style().subElementRect(part, option, choice)
            point = choice.mapTo(window, rect.topLeft())
            image = window.grab().toImage()
            scale = image.devicePixelRatio()
            x = int((point.x() + 1) * scale)
            y = int((point.y() + rect.height() / 2) * scale)
            bg_x = int((point.x() + rect.width() + 1) * scale)
            ratio = contrast_ratio(
                image.pixelColor(x, y).getRgbF(), image.pixelColor(bg_x, y).getRgbF()
            )
            assert ratio >= 3, ("选择控件键盘焦点过淡", choice.text(), ratio)
        assert not check.isChecked() and radio.isChecked()
        assert partial.checkState() == core.Qt.CheckState.PartiallyChecked
        test.keyClick(radio, core.Qt.Key.Key_Tab)
        test.qWait(200)
        assert slider.hasFocus()
        option = widgets.QStyleOptionSlider()
        slider.initStyleOption(option)
        rect = slider.style().subControlRect(cc.CC_Slider, option, sc.SC_SliderHandle, slider)
        image = slider.grab(rect).toImage()
        ink = option.palette.text() if contrast else option.palette.link()
        assert image.pixelColor(image.rect().center()) == ink.color(), "键盘焦点未填充滑块"
        if version == 5:
            # 仅普通主题替换轨道色，高对比应逐像素保留 Breeze 的绘制。
            gui = import_module("PyQt5.QtGui")
            option.subControls = sc.SC_SliderGroove
            warden = app.style().baseStyle()

            def groove(renderer):
                image = gui.QImage(slider.size(), gui.QImage.Format.Format_ARGB32_Premultiplied)
                image.fill(0)
                painter = gui.QPainter(image)
                renderer.drawComplexControl(cc.CC_Slider, option, painter, slider)
                painter.end()
                return image

            actual = groove(warden)
            if not contrast:
                option.palette.setColor(gui.QPalette.ColorRole.Highlight, ink.color())
            expected = groove(warden.baseStyle())
            assert actual == expected, "Qt 5 滑块轨道色不符合对比度偏好"
        action.setFocus()
        # 用实际手柄区域采样，避免把轨道或焦点框误认为手柄描边。
        for orientation in (core.Qt.Orientation.Horizontal, core.Qt.Orientation.Vertical):
            probe = widgets.QSlider(orientation)
            horizontal = orientation == core.Qt.Orientation.Horizontal
            probe.resize(160 if horizontal else 32, 32 if horizontal else 160)
            for value in (0, 37, 99):
                probe.setValue(value)
                probe.setInvertedAppearance(value == 37)
                option = widgets.QStyleOptionSlider()
                probe.initStyleOption(option)
                handle = sc.SC_SliderHandle
                rect = probe.style().subControlRect(cc.CC_Slider, option, handle, probe)
                hit = probe.style().hitTestComplexControl(
                    cc.CC_Slider, option, rect.center(), probe
                )
                assert hit == handle and probe.rect().contains(rect.center())
                image = probe.grab(rect).toImage()
                ink = option.palette.text() if contrast else option.palette.link()
                outline = sum(
                    image.pixelColor(x, y) == ink.color()
                    for x in range(image.width())
                    for y in range(image.height())
                )
                assert outline >= image.width(), ("滑块轮廓不可见", orientation, value, outline)
    for direction in (core.Qt.LayoutDirection.LeftToRight, core.Qt.LayoutDirection.RightToLeft):
        for control, option, kind, part in (
            (spin, widgets.QStyleOptionSpinBox(), cc.CC_SpinBox, sc.SC_SpinBoxUp),
            (spin, widgets.QStyleOptionSpinBox(), cc.CC_SpinBox, sc.SC_SpinBoxDown),
            (combo, widgets.QStyleOptionComboBox(), cc.CC_ComboBox, sc.SC_ComboBoxArrow),
        ):
            control.setLayoutDirection(direction)
            app.processEvents()
            control.initStyleOption(option)
            control_style = control.style()
            rect = control_style.subControlRect(kind, option, part, control)
            assert not rect.isEmpty() and control.rect().contains(rect.center())
            assert control_style.hitTestComplexControl(kind, option, rect.center(), control) == part
            test.mouseClick(control, left, pos=rect.center())
            if control is spin:
                assert spin.value() == (43 if part == sc.SC_SpinBoxUp else 42), "步进按钮命中失败"
            else:
                assert combo.view().isVisible(), "下拉框未展开"
                combo.hidePopup()
        spin.unsetLayoutDirection()
        combo.unsetLayoutDirection()
    test.qWait(60)
    window.activateWindow()
    assert len(table.selectedItems()) == 2
    entry.setSelection(0, 4)
    assert entry.selectedText() == "Work"
    cell = table.item(1, 0)
    table.setFocus()
    table.setCurrentItem(cell)
    table.editItem(cell)
    app.processEvents()
    inline = table.findChild(widgets.QLineEdit)
    assert inline is not None and inline.height() <= table.rowHeight(1)
    inline.selectAll()
    test.keyClicks(inline, "Input")
    assert inline.text() == "Input", inline.text()
    test.keyClick(inline, core.Qt.Key.Key_Return)
    test.qWait(60)
    assert cell.text() == "Input", cell.text()
    # 运行中换色时不得继续使用初始化时的选中背景。
    if style == "Warden":
        gui = import_module(f"PyQt{version}.QtGui")
        original_palette = app.palette()
        new_palette = gui.QPalette(original_palette)
        marker = gui.QColor("#358475")
        new_palette.setColor(gui.QPalette.ColorRole.Highlight, marker)
        app.setPalette(new_palette)
        toggle.setChecked(True)
        app.processEvents()
        image = toggle.grab().toImage()
        # 按区域核对，窄窗口下文字位置与字体抗锯齿会覆盖单个采样点。
        pixels = [
            image.pixelColor(x, y)
            for x in range(0, image.width(), 4)
            for y in range(0, image.height(), 4)
        ]
        target = app.palette().text().color() if contrast else marker
        assert pixels.count(target) > len(pixels) // 3, "运行中切换调色板失败"
        app.setPalette(original_palette)
    # 不能将不确定进度条绘制成静止的百分比条。
    progress.setRange(0, 0)
    test.qWait(60)
    frame = progress.grab().toImage()
    test.qWait(250)
    if not reduced:
        assert frame != progress.grab().toImage(), "忙碌进度条没有更新"
    # 复合输入框、菜单、日历和对话框保留各自的子控件及键盘语义。
    menu.addSeparator()
    unavailable = menu.addAction("Disabled")
    unavailable.setEnabled(False)
    nested = menu.addMenu("More")
    nested.addAction("Details")
    menu.popup(tool.mapToGlobal(core.QPoint(0, tool.height())))
    test.qWait(60)
    assert menu.isVisible(), "工具栏菜单未显示"
    assert not unavailable.isEnabled()
    test.keyClick(menu, core.Qt.Key.Key_Escape)
    assert not menu.isVisible()
    dialog = widgets.QDialog()
    layout = widgets.QVBoxLayout(dialog)
    search = widgets.QLineEdit("Search")
    search.setClearButtonEnabled(True)
    layout.addWidget(search)
    editable = widgets.QComboBox()
    editable.setEditable(True)
    editable.addItem("Manual")
    layout.addWidget(editable)
    date = widgets.QDateEdit(core.QDate(2026, 1, 5))
    date.setCalendarPopup(True)
    layout.addWidget(date)
    buttons = widgets.QDialogButtonBox.StandardButton
    box = widgets.QDialogButtonBox(buttons.Ok | buttons.Cancel)
    roles = widgets.QDialogButtonBox.ButtonRole
    discard = box.addButton("Discard", roles.DestructiveRole)
    assert box.buttonRole(discard) == roles.DestructiveRole
    assert box.buttonRole(box.button(buttons.Cancel)) == roles.RejectRole
    layout.addWidget(box)
    box.accepted.connect(dialog.accept)
    dialog.show()
    test.qWait(60)
    editable.lineEdit().selectAll()
    test.keyClicks(editable.lineEdit(), "Typed")
    assert editable.currentText() == "Typed"
    if style == "Warden":
        assert search.height() >= 40 and box.button(buttons.Ok).height() >= 38
    discard.setFocus()
    test.qWait(60)
    assert dialog.focusWidget() == discard
    assert dialog.grab().save(str(output.with_name(output.stem + "-danger.png")))
    test.mousePress(discard, left)
    assert discard.isDown()
    test.mouseRelease(discard, left)
    assert dialog.isVisible() and dialog.result() == 0
    discard.setDisabled(True)
    test.mouseClick(discard, left)
    assert not discard.isDown() and not discard.hasFocus()
    assert dialog.isVisible() and dialog.result() == 0
    test.mouseClick(box.button(buttons.Ok), left)
    assert dialog.result() == 1
    advanced = widgets.QMainWindow()
    group = widgets.QGroupBox("Schedule")
    group.setCheckable(True)
    pane = widgets.QVBoxLayout(group)
    calendar = widgets.QCalendarWidget()
    calendar.setSelectedDate(core.QDate(2026, 1, 9))
    pane.addWidget(calendar)
    clock = widgets.QTimeEdit(core.QTime(12, 30))
    pane.addWidget(clock)
    advanced.setCentralWidget(group)
    dock = widgets.QDockWidget("Details")
    dock.setWidget(widgets.QLabel("Local time"))
    area = core.Qt.DockWidgetArea
    advanced.addDockWidget(area.BottomDockWidgetArea, dock)
    advanced.show()
    test.qWait(100)
    group.setFocus()
    test.keyClick(group, core.Qt.Key.Key_Space)
    assert not calendar.isEnabled()
    test.keyClick(group, core.Qt.Key.Key_Space)
    assert calendar.isEnabled()
    calendar.setFocus()
    test.keyClick(calendar.focusProxy() or calendar, core.Qt.Key.Key_Right)
    assert calendar.selectedDate().day() == 10
    clock.setCurrentSection(widgets.QDateTimeEdit.Section.MinuteSection)
    test.keyClick(clock, core.Qt.Key.Key_Up)
    assert clock.time().minute() == 31
    assert advanced.dockWidgetArea(dock) == area.BottomDockWidgetArea
    dock.close()
    assert dock.isHidden()
    dock.show()
    assert advanced.grab().save(str(output.with_name(output.stem + "-detail.png")))
    advanced.close()
    window.close()


def run(controls, output, config, width, style, qt_only):
    palette = Path(tomllib.loads(config.read_text())["templates"]["qt6_noctalia"]["input_path"])
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        with subprocess.Popen(
            [
                "Xvfb",
                "-displayfd",
                "1",
                "-screen",
                "0",
                "1600x1400x24",
                "-nolisten",
                "tcp",
                "-noreset",
            ],
            stdout=subprocess.PIPE,
        ) as display:
            try:
                number = int(display.stdout.readline())
                for mode in ("light", "dark"):
                    root = base / mode
                    root.mkdir(mode=0o700)
                    env = dict(
                        os.environ,
                        HOME=str(root),
                        XDG_CONFIG_HOME=str(root),
                        XDG_DATA_HOME=str(root / "data"),
                        XDG_CACHE_HOME=str(root / "cache"),
                        XDG_RUNTIME_DIR=str(root),
                        XDG_STATE_HOME=str(root / "state"),
                        DBUS_SESSION_BUS_ADDRESS=f"unix:path={root}/no-bus",
                        DISPLAY=f":{number}",
                        GDK_BACKEND="x11",
                        GSK_RENDERER="cairo",
                        GTK_A11Y="none",
                        NO_AT_BRIDGE="1",
                        GSETTINGS_BACKEND="memory",
                        QT_QPA_PLATFORM="offscreen",
                        WARDEN_TEST_STYLE=style,
                        QT_QPA_PLATFORMTHEME="qt5ct",
                    )
                    env.pop("WAYLAND_DISPLAY", None)
                    env.pop("QT_STYLE_OVERRIDE", None)
                    if profile := env.get("WARDEN_TEST_PROFILE"):
                        # Nix 的 Qt 5 会先从 PATH 派生插件路径，仅调整 QT_PLUGIN_PATH 会误测已安装版。
                        paths = sorted(Path(profile).glob("lib/qt-*/plugins"))
                        env["PATH"] = os.pathsep.join([str(Path(profile) / "bin"), env["PATH"]])
                        env["QT_PLUGIN_PATH"] = os.pathsep.join(
                            [*map(str, paths), env.get("QT_PLUGIN_PATH", "")]
                        ).rstrip(os.pathsep)
                    if style == "Fusion":
                        env["QT_STYLE_OVERRIDE"] = style
                    prepare(root, controls, palette, mode, env)
                    if style == "Warden":
                        # 模拟没有 argv[0] 的 Qt 5 进程，创建工具栏会触发图标尺寸查询。
                        subprocess.run(
                            [
                                sys.executable,
                                "-c",
                                (
                                    "from PyQt5.QtWidgets import QApplication, QToolBar; "
                                    "app = QApplication([]); bar = QToolBar(); "
                                    "assert app.style().baseStyle().baseStyle().objectName().lower() == 'fusion'"
                                ),
                            ],
                            env=env,
                            check=True,
                            timeout=10,
                        )
                    for version in (5, 6) if qt_only else (3, 4, 5, 6):
                        env["GTK_THEME"] = (
                            "adw-gtk3" + ("-dark" if mode == "dark" else "")
                            if version == 3
                            else f"Default:{mode}"
                        )
                        toolkit = "gtk" if version < 5 else "qt"
                        image = output / f"{toolkit}{version}-{mode}.png"
                        subprocess.run(
                            [
                                sys.executable,
                                __file__,
                                "--child",
                                str(version),
                                "--controls",
                                controls,
                                "--width",
                                str(width),
                                image,
                            ],
                            env=env,
                            check=True,
                            timeout=30,
                        )
                        print(image, flush=True)
            finally:
                display.terminate()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--config", type=Path, default=Path.home() / ".config/matugen/config.toml")
    parser.add_argument("--controls", type=Path, default=CONTROLS)
    parser.add_argument("--width", type=int, default=520, help="测试窗口初始宽度（逻辑像素）")
    parser.add_argument("--style", choices=("Warden", "Breeze", "Fusion"), default="Warden")
    parser.add_argument("--qt-only", action="store_true", help="只测试 Qt Widgets")
    parser.add_argument("--child", type=int, help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.child in (3, 4):
        gtk(args.child, args.output, args.width)
    elif args.child in (5, 6):
        qt(args.child, args.output, args.controls, args.width)
    else:
        run(
            args.controls.resolve(),
            args.output.resolve(),
            args.config,
            args.width,
            args.style,
            args.qt_only,
        )
