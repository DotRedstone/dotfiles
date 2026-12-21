"""Camoufox 管理器的本地界面样式，仅监听 DMS 色板。"""

from pathlib import Path

from PyQt6.QtCore import QFileSystemWatcher, QTimer
from PyQt6.QtGui import QColor, QFont, QFontDatabase, QPalette


def install_theme(app):
    app.setStyle("Fusion")
    app.setFont(QFont(["Maple Mono NF", "FZYJHK B", "sans-serif"], 11))
    style = Path(STYLE_FILE).read_text()
    colors = Path.home() / ".cache/dms/dms-colors.json"
    watcher = QFileSystemWatcher(app)
    last_scheme = None
    timer = QTimer(app)
    timer.setSingleShot(True)

    def reload_palette():
        nonlocal last_scheme
        # Matugen 可能通过替换文件更新色板，目录通知用于重新绑定文件。
        if colors.is_file() and str(colors) not in watcher.files():
            watcher.addPath(str(colors))
        try:
            data = json.loads(colors.read_text())
            scheme = data["colors"][data["mode"]]
            if scheme == last_scheme:
                return
            palette = QPalette()
            roles = QPalette.ColorRole
            for role, name in {
                roles.Window: "surface_container_low",
                roles.WindowText: "on_surface",
                roles.Base: "surface_container" if data["mode"] == "dark" else "surface",
                roles.Text: "on_surface",
                roles.PlaceholderText: "on_surface_variant",
                roles.AlternateBase: "surface_container_high",
                roles.Button: "surface_container_highest",
                roles.ButtonText: "on_surface",
                roles.Highlight: "primary",
                roles.HighlightedText: "on_primary",
                roles.Midlight: "secondary_container",
                roles.Mid: "outline_variant",
                roles.Link: "error",
                roles.ToolTipBase: "surface_container_highest",
                roles.ToolTipText: "on_surface",
            }.items():
                value = QColor(scheme[name])
                if not value.isValid():
                    return
                palette.setColor(role, value)
        except (OSError, ValueError, TypeError, KeyError):
            return
        last_scheme = scheme
        if palette != app.palette():
            # Qt 在应用样式表时解析 palette()，换色后需要重新解析。
            app.setStyleSheet("")
            app.setPalette(palette)
            app.setStyleSheet(style)

    if colors.parent.is_dir():
        watcher.addPath(str(colors.parent))
    watcher.fileChanged.connect(lambda _: timer.start(120))
    watcher.directoryChanged.connect(lambda _: timer.start(120))
    timer.timeout.connect(reload_palette)
    reload_palette()
    if not app.styleSheet():
        app.setStyleSheet(style)


def title_row(text):
    row = QHBoxLayout()
    row.setSpacing(12)
    if "MonetCraft Solid" in QFontDatabase.families():
        logo = QLabel(chr(0x1010C8))
        logo.setObjectName("logo")
        logo.setFixedSize(44, 44)
        logo.setAlignment(Qt.AlignmentFlag.AlignCenter)
        row.addWidget(logo)
    label = QLabel(text)
    label.setObjectName("heading")
    row.addWidget(label)
    row.addStretch()
    return row
