# ---
# Module: Dolphin Theme Sync
# Description: 将 DMS 的 Matugen 色板同步到 Dolphin 和 KDE 文件选择器
# Scope: Home Manager
# ---

{ pkgs, ... }:

let
  iconPython = pkgs.python3.withPackages (ps: [ ps.fonttools ]);
  kdeglobalsInjector = pkgs.writeShellScriptBin "kdeglobals-injector" ''
    set -eu
    exec ${iconPython}/bin/python3 -B - <<'EOF'
from configparser import RawConfigParser
from io import StringIO
from pathlib import Path
import json
import os
import runpy
import subprocess
import sys
import tempfile

def hex_to_rgb(hex_str):
    hex_str = hex_str.lstrip('#')
    if len(hex_str) == 6:
        r, g, b = int(hex_str[0:2], 16), int(hex_str[2:4], 16), int(hex_str[4:6], 16)
        return f"{r},{g},{b}"
    raise ValueError("Invalid KDE color")

colors_file = os.path.expanduser("~/.cache/dolphin-noctalia-theme/colors.json")
wal_file = os.path.expanduser("~/.cache/wal/colors.json")

data = None
if os.path.exists(colors_file):
    try:
        with open(colors_file, "r") as f:
            data = json.load(f)
    except Exception:
        pass

# 图标和 KDE 读取同一份色板快照，避免换壁纸时两次读取跨越不同版本。
session = os.getenv("DBUS_SESSION_BUS_ADDRESS")
icons_changed = False
icons = os.getenv("WARDEN_ICON_THEME")
if data:
    try:
        sync = runpy.run_path("${../theme/monetcraft.py}")["sync_with_status"]
        icons, icons_changed = sync(data)
    except Exception as error:
        print(f"MonetCraft: {error}", file=sys.stderr)
    else:
        if session:
            subprocess.run(["${pkgs.glib}/bin/gsettings", "set",
                            "org.gnome.desktop.interface", "icon-theme", icons])

if not data and os.path.exists(wal_file):
    try:
        with open(wal_file, "r") as f:
            wal_data = json.load(f)
            data = {
                "mode": "dark",
                "surface": wal_data["special"]["background"],
                "on_surface": wal_data["special"]["foreground"],
                "surface_variant": wal_data["colors"]["color10"],
                "on_surface_variant": wal_data["colors"]["color15"],
                "primary": wal_data["colors"]["color1"],
                "on_primary": "#141318",
                "primary_container": wal_data["colors"]["color9"],
                "outline": wal_data["colors"]["color8"],
            }
    except Exception:
        pass

if not data:
    exit(0)

is_dark = data.get("mode", "dark") != "light"
icon_theme = icons or ("Papirus-Dark" if is_dark else "Papirus-Light")

# 同一套不透明色阶用于工具栏、侧栏、文件画布和选中项。
surface = data["surface"]
container = data.get("surface_container", data["surface_variant"])
def tint(base, strength):
    bg = bytes.fromhex(base.lstrip("#"))
    accent = bytes.fromhex(data["primary"].lstrip("#"))
    return ",".join(str(round(x + (y-x)*strength)) for x,y in zip(bg, accent, strict=True))

bg_window = tint(data.get("surface_container_low", surface) if is_dark else container, 0.04)
variant_window = hex_to_rgb(container)
bg_view = hex_to_rgb(data.get("surface_container_high", container) if is_dark else surface)
variant_view = hex_to_rgb(container if is_dark else data.get("surface_container_low", surface))
bg_header = bg_window
variant_header = variant_window
fg = hex_to_rgb(data["on_surface"])
variant_fg = hex_to_rgb(data["on_surface_variant"])
primary = hex_to_rgb(data["primary"])
selection = tint(data.get("secondary_container", data["primary_container"]), 0.14)
on_selection = hex_to_rgb(data.get("on_secondary_container", data["on_surface"]))
variant = tint(data.get("surface_container_high", container), 0.13)
negative = hex_to_rgb(data.get("error", "#ffb4ab" if is_dark else "#ba1a1a"))
positive = "143,218,166" if is_dark else "25,103,59"

content = f"""[General]
ColorScheme=noctalia
Name=noctalia
TerminalApplication=ghostty
TerminalService=com.mitchellh.ghostty.desktop
font=Maple Mono NF,11,-1,5,50,0,0,0,0,0
fixed=Maple Mono NF,11,-1,5,50,0,0,0,0,0
smallestReadableFont=Maple Mono NF,9,-1,5,50,0,0,0,0,0
toolBarFont=Maple Mono NF,10,-1,5,50,0,0,0,0,0
menuFont=Maple Mono NF,10,-1,5,50,0,0,0,0,0
AccentColor={primary}
LastUsedCustomAccentColor={primary}
accentColorFromWallpaper=false

[KDE]
colorScheme=noctalia
widgetStyle=Breeze
ShowIconsInMenuItems=true
ShowIconsOnPushButtons=false

[Icons]
Theme={icon_theme}

[Colors:Window]
BackgroundNormal={bg_window}
BackgroundAlternate={variant_window}
ForegroundNormal={fg}
ForegroundInactive={variant_fg}
ForegroundActive={primary}
ForegroundLink={primary}
ForegroundVisited={variant_fg}
ForegroundNegative={negative}
ForegroundNeutral={primary}
ForegroundPositive={positive}
DecorationFocus={primary}
DecorationHover={primary}

[Colors:View]
BackgroundNormal={bg_view}
BackgroundAlternate={variant_view}
ForegroundNormal={fg}
ForegroundInactive={variant_fg}
ForegroundActive={primary}
ForegroundLink={primary}
ForegroundVisited={variant_fg}
ForegroundNegative={negative}
ForegroundNeutral={primary}
ForegroundPositive={positive}
DecorationFocus={primary}
DecorationHover={primary}

[Colors:Button]
BackgroundNormal={variant}
BackgroundAlternate={selection}
ForegroundNormal={fg}
ForegroundInactive={variant_fg}
ForegroundActive={primary}
ForegroundLink={primary}
ForegroundVisited={variant_fg}
ForegroundNegative={negative}
ForegroundNeutral={primary}
ForegroundPositive={positive}
DecorationFocus={primary}
DecorationHover={primary}

[Colors:Selection]
BackgroundNormal={selection}
BackgroundAlternate={selection}
ForegroundNormal={on_selection}
ForegroundInactive={on_selection}
ForegroundActive={on_selection}
ForegroundLink={on_selection}
DecorationFocus={primary}
DecorationHover={primary}

[Colors:Header]
BackgroundNormal={bg_header}
BackgroundAlternate={variant_header}
ForegroundNormal={fg}
ForegroundInactive={variant_fg}
ForegroundActive={primary}
DecorationFocus={primary}
DecorationHover={primary}

[Colors:Header][Inactive]
BackgroundNormal={bg_header}
BackgroundAlternate={variant_header}
ForegroundNormal={variant_fg}
ForegroundInactive={variant_fg}
DecorationFocus={primary}
DecorationHover={primary}

[Colors:Tooltip]
BackgroundNormal={variant}
BackgroundAlternate={bg_window}
ForegroundNormal={fg}
ForegroundInactive={variant_fg}
DecorationFocus={primary}
DecorationHover={primary}

[WM]
activeBackground={bg_window}
activeForeground={fg}
inactiveBackground={bg_window}
inactiveForeground={variant_fg}
"""

# 只接管模板列出的键，保留 KDE 写入的文件对话框偏好和其它应用设置。
target = Path.home() / ".config/kdeglobals"
scheme = Path.home() / ".local/share/color-schemes/noctalia.colors"
config = RawConfigParser(strict=False, delimiters=("=",))
config.optionxform = str
previous = target.read_bytes() if target.exists() else None
if previous is not None:
    config.read_string(previous.decode("utf-8"))
config.read_string(content)
places = "KFileDialog Settings"
if not config.has_section(places):
    config.add_section(places)
config[places].setdefault("Places Icons Auto-resize", "false")
config[places].setdefault("Places Icons Static Size", "22")

merged = StringIO()
config.write(merged, space_around_delimiters=False)
changed = icons_changed
for path, text in ((scheme, content), (target, merged.getvalue())):
    old = previous if path == target else (path.read_bytes() if path.exists() else None)
    if old == text.encode("utf-8"):
        continue
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile("w", dir=path.parent, encoding="utf-8", delete=False) as tmp:
        tmp.write(text)
    os.replace(tmp.name, path)
    changed = True

# 同一明暗模式下换壁纸时主题名称不变，仍需通知 KDE 刷新图标。
if session and changed:
    for event in (0, 4):
        subprocess.run(["${pkgs.dbus}/bin/dbus-send", "--session", "--type=signal",
                        "/KGlobalSettings", "org.kde.KGlobalSettings.notifyChange",
                        f"int32:{event}", "int32:0"], check=True)
EOF
  '';
in {
  home.packages = [ kdeglobalsInjector ];
}
