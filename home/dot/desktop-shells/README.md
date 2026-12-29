# DMS 2 桌面外壳

Warden 仅启动 DMS 2。[用户服务](./dms.nix)负责运行依赖、首次布局与[默认快捷键](./dms-binds.kdl)。
[构建定义](./dms-package.nix)锁定 Dux Shell 与公共组件源码，[应用模板](./dms-templates.nix)生成 Matugen 配置。
`dms-color-scheme.nix` 同步编辑器明暗主题，[插件激活步骤](./dms-plugin-patches.nix)维护 ScreenshotPlus 的 PNG 复制、手机互联图标、热力图和 [SSH Connections](./warden/ssh/README.md)。
跨模块改动先看[桌面集成与验收](../../../docs/desktop-integration.md)，用 `python3 -IB scripts/audit-dms-patches.py` 在仓库根目录核对接入顺序。

## 主题来源

DMS 从锁定的 Noctalia 源码读取取色模板。应用仍沿用已有的颜色文件路径。
仓库中的 [用户模板](./user-templates.toml) 以及
`~/.local/state/noctalia/community-templates/` 中的社区模板由 Matugen 使用。
迁移时保留这些模板和 `~/.config/niri/noctalia.kdl`，无需启动 Noctalia 服务。
新机器需单独提供社区模板并逐项检查 Matugen 输入路径。

[色板补丁](./warden/palette.patch) 将 [配色规则](./warden/palette.go) 接入 DMS 的 Matugen 生成器。
动态 2025 方案在标准对比度下按壁纸前景色压低浅色面板亮度，选中块单独混入主色。
默认终端色板的深色底使用 `surface_container_high`，浅色底使用 `surface`。Ghostty 背景跟随 ANSI 0，
ANSI 1 至 15 按 4.5∶1 的文字对比度目标校正。自选终端色板沿用上游算法。
切换日夜后用 `ghostty +show-config` 核对背景、文字、选中态和 ANSI 色，再检查
`~/.cache/dms/dms-colors.json` 的两套 `colors`。应用内固定色和网页内容需要单独检查。

壁纸取色页直接展示当前规范可用的 Matugen 方案，和主题页共用预览及选择状态。2025 规范提供 Tonal Spot、Vibrant、Expressive、Neutral。2021 规范还提供其他方案，实际选项由运行版本决定。

## Warden 外观

Warden 以原生 Android 的 Material 3 Expressive 为视觉参照。控件按功能分组，用动态语义色、字重和形状区分层级与选中状态。桌面端保留键盘焦点、鼠标悬停、紧凑布局和减少动效设置。验收时对照同类 Android 系统控件，分别检查明暗主题、长文本与两屏缩放。

[控制中心](./warden/controls/README.md)按样式和圆角偏好绘制开关。[音量和亮度浮层](./warden/osd/level.patch)为常显数值预留空间。[快捷键面板](./warden/keys/README.md)支持按组合键的显示符号检索。

在 DMS 的顶栏外观页通过「组件样式」选择自动、药丸、分段或扁平。自动沿用当前预设，其他三项按栏覆盖组件外形。自动与药丸都将原生 widgetStyle 保存为 pills，使用 wardenAutoGroup 区分，旧布局默认自动。独立插件开启桌面混搭时由插件的 BarTile 控制底板与铃铛前景，修改内置底板不会改变混搭层。

内置自动布局在横栏按实际显示顺序拼接相邻的小控件，长度上限为控件厚度的三倍。隐藏项不占位，溢出入口、分隔符、启动按钮、时钟、音乐、工作区、托盘和宽控件断开。颜色和资源进度条单独判断，不依赖插件分组名单。

[构建定义](./dms-package.nix)将 Go 主程序与上游界面打包为基础层，所有 Warden 界面修改在第二层执行。
[通知](./warden/notifications.patch)提供窗口匹配逻辑，[托盘](./warden/tray.patch)复用它。
[启动器](./warden/launcher.patch)和[剪贴板](./dms-clipboard.patch)在公共控件和外观补丁前应用。
补丁顺序以构建定义为准，升级时先核对首个失败的上下文，禁止反向应用。
`ui/` 只保存新增组件，`common.patch` 调整公共控件与插件设置，`shell.patch` 调整顶栏、控制中心、启动器和通知等界面。
`settings.py` 登记设置搜索入口和 Warden 专属文案。所有界面补丁都要求零模糊匹配。

[弹窗性能补丁](./warden/popup-performance.patch)将概览搜索延迟到首次输入。普通通知在焦点屏立即创建，其他屏幕的创建定时器最多等待 100 毫秒。紧急通知、短超时通知和减弱动效模式跳过等待。
正常退出后，每屏最多保留一个已隐藏并清空数据的通知窗口，空闲 20 秒后销毁。带图、带动作、展开过或发生交互的窗口不进入复用队列。
使用 `sway-unwrapped`、`wtype` 和 `qs` 运行 [双屏回归](../../../scripts/test-dms-popups.py)。测试在独立的无头合成器中使用合成通知。回退窗口复用时保留原有的错峰和概览补丁，重新构建后核对运行中的 Quickshell 路径。

首次启动前若 DMS 设置、已有布局和布局的 `.disabled` 标记均不存在，服务从 [layout.json](./warden/layout.json) 初始化
`~/.config/dms/config.d/90-warden-md3.json`。已有桌面由用户维护此文件，更新包不会替换它。
已有布局可用[迁移工具](./warden/layout/README.md)单独预览顶栏、控制中心和 Dock 的改动。
[锁屏视觉](./warden/lock/README.md)沿用当前控件与隐私设置。[山湖壁纸调度](./warden/wallpaper/README.md)默认关闭。
顶栏与控制中心复用电池详情中的[临时充满开关](../../../docs/maintenance.md#warden-电池养护)。
布局只声明组件位置，社区插件另行安装。试用插件的布局和快捷键只在本机配置。

Home Manager 激活时对独立检出的 `githubHeatmapRevive` 2.1.0 应用[热力图补丁](./warden/githubHeatmapRevive-2.1.0.patch)。
同账号、同周起始日的顶栏实例共享在途请求，日历数据不变时保留已有缓存。用 `python3 scripts/test-dms-heatmap.py` 在 Wayland 会话中执行合成双屏测试。
插件目录独立于 Home Manager generation。升级前如需撤销本地修改，在仓库根目录执行以下命令。保留[激活步骤](./dms-plugin-patches.nix)时，下次 `hms` 会为匹配的版本重新应用补丁。

```bash
plugin="$HOME/.config/dms/plugins/githubHeatmapRevive"
patch="$PWD/home/dot/desktop-shells/warden/githubHeatmapRevive-2.1.0.patch"
git -C "$plugin" apply -R --check "$patch" &&
  git -C "$plugin" apply -R "$patch" &&
  dms ipc call plugins reload githubHeatmapRevive
```

按[部署与回退](../../../docs/desktop-integration.md#部署与回退)核对世代并持锁回退。若曾用 systemd 覆盖文件试用其他外壳，
一并核对 `DropInPaths` 和实际进程的 QML 路径。布局单独备份，恢复前先比较后续变动。

### 界面字体

[系统默认字体](../../../modules/system/fonts.nix)与[用户字体规则](../theme/packages.nix)优先使用 Maple Mono NF，中文回退到 FZYJHK B。
DMS 新布局和 GTK、Qt 界面使用 Inter，DMS 展示字体为 Inter Display，等宽字体保留 Maple Mono NF。
已有 DMS 布局保留原字体。需要同步时，在字体设置中调整正文和展示两项，或分别执行
`dms ipc call settings set fontFamily "Inter"` 和 `dms ipc call settings set displayFontFamily "Inter Display"`。
回退时只恢复这两项之前的值，保留 `monoFontFamily` 和其他布局设置。
用 `fc-match 'system-ui:charset=41'`、`fc-match 'system-ui:charset=4e2d'` 与 `dms ipc call settings get fontFamily` 分别核对英文、中文和外壳设置。
Zen 的浏览器控件与默认西文字体沿用浏览器自身的配置，网页仍可指定自己的字体。

### MonetCraft 图标

R4 的 `SHA256SUMS` 摘要和安装目录标识见下方。升级图标包时同步核对两者。
在仓库根目录运行以下检查。临时 HOME 用于比对安装产物，不改当前版本。

```bash
(
  set -eu
  src=/path/to/MonetCraft-C-R4
  (cd "$src" && printf '%s  SHA256SUMS\n' 1544bbcd1000ef6e2c9c0eee478c6378c3a1108373c091cda43edcdd38d2520c |
    sha256sum -c - && sha256sum --quiet -c SHA256SUMS)
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  HOME="$tmp" XDG_CACHE_HOME="$tmp/.cache" python3 home/dot/desktop-shells/warden/install-monetcraft.py "$src"
  test "$(readlink "$tmp/.local/share/warden-monetcraft/current")" = f9322ed1ef552a8a
)
```

正式安装执行 `python3 home/dot/desktop-shells/warden/install-monetcraft.py /path/to/MonetCraft-C-R4`。
脚本读取 `Fonts/` 的两份字体、码位表、DMS 名称表和桌面别名，以及 `icons.tsv` 和明暗两套 SVG 主题，写入
`~/.local/share/warden-monetcraft/` 的版本目录并切换 `current` 链接。字体和品牌资源不随仓库分发。应用 SVG 使用原包配色角色，应用别名与 Material 符号分开解析。

首次接入需构建并激活 Home Manager。安装器会强制刷新用户字体目录的缓存。
手动切换 `current` 回退时运行 `fc-cache -f ~/.local/share/fonts`，避免继续使用旧码位表。
图标包变化后，在已解锁的桌面重启 `dms.service` 并检查 Matugen 的运行结果。

- R4 为 Camoufox、连点器、Qt5ct、Qt6ct、键盘布局测试器和 NixOS 手册使用独立图标名。
  前两项由各自的桌面入口声明，其余由[主题模块](../theme/packages.nix)维护。未安装 R4 时由 hicolor 提供 Papirus 回退。
  验证 KDE Connect 时分别核对主题的 `apps` 与 `devices` 两处同名图标，保留设备状态图标。
- R3 增加移动网络和鼠标符号。Home Manager 激活时为插件管理器安装的 dankKDEConnect 3.0.1
  应用[手机互联补丁](./warden/dankKDEConnect-3.0.1.patch)，区分 KDE Connect 与 Valent 的五档信号，并在媒体图标加载失败时显示音符。
  升级插件或回退前，在 dotfiles 根目录执行
  `git -C "$HOME/.config/dms/plugins/dankKDEConnect/.." apply --check -R --directory=DankKDEConnect "$PWD/home/dot/desktop-shells/warden/dankKDEConnect-3.0.1.patch"`，
  确认通过后去掉 `--check` 再执行。相同版本下再次激活会重新应用补丁。
- `kdeglobals-injector` 调用 [主题渲染脚本](../theme/monetcraft.py)，只替换 SVG 标明的颜色角色。
  微信、QQ、Orca IDE、FuoEvolve 缺少应用 SVG 时，渲染器从本地实心字体生成对应图标，使用主色容器和配对前景色。
  本地启动项分别使用 `Icon=orca-ide` 和 `Icon=fuoevolve`，避免绝对路径跳过主题。通用开发和文件管理器图标不映射到品牌。
  Antigravity Manager 的 `am-gui` 复用 `mc_antigravity_tools` 与对应 SVG。托盘同时核对通用 `main-tray` 标识和 `am-gui` 标题，避免误配其他 Tauri 应用。
  Orca IDE 的 Wayland 窗口上报 `orca`。在 DMS 运行中应用的 `appIdSubstitutions` 添加精确规则 `orca` → `orca-ide`，避免 Dock 选中同名读屏软件图标。保留系统的 `orca` 图标。
  应用字形优先匹配完整 ID，再尝试去掉文件扩展名。Telegram 的 `org.telegram.desktop` 和窗口类名 `TelegramDesktop` 共用 `mc_telegram`。
  渲染完成后原子更新 ~/.local/share/warden-monetcraft/rendered/dock.json。Dock 按索引读取带色板摘要的 SVG 路径，避免同一明暗模式下换壁纸仍命中旧图片。未命中时沿用 DMS 路径。悬停只放大图标时启用 magnification 并关闭 magnificationExpand。
  同一轮取色按 SVG 内容复用计算结果，各入口仍写入独立文件。相同色板不重复替换已有链接、Dock 索引和 KDE 配置。索引缺失或损坏时重新生成，图标或配色变更后通知 KDE。
  KDE 使用当前明暗变体，GTK 和 Qt 可通过 `~/.local/share/icons/MonetCraft-Warden` 访问同一套图标。
  DMS 的 [MonetCraft 图标索引](./warden/icon-index.patch)在应用列表变化后检查继承目录顺序、链接目标、可写目录内的图标和散落图标。输入未变时复用当前进程的映射，不写磁盘缓存。仅 Warden 构建的只读回退集使用 Nix 路径判断变化。扫描失败或超时不会保存可复用的缓存键。
  [回退索引](../theme/icon-fallback.py) 在构建时按 Papirus、Breeze 的继承顺序为每个名称保留一个可缩放 SVG，生成明暗两套 GTK 缓存，最后回退到 hicolor。
  DMS 使用随回退集生成的 `dms-index-v1.tsv`，按名称首尾字符分组。每组保存名称到相对目录的 JSON 映射，首次查询时解析并沿用上游评分。[扫描脚本](./warden/icon-index.sh)对缺少索引的旧版回退集只跟随根目录链接，对用户自建的同名主题仍跟随全部链接。
  [DMS 启动器](./dms-package.nix)通过专用的 `libexec` 目录运行 Quickshell，避免重复添加应用目录导致 `DesktopEntries` 监听整个 `/nix/store`。升级 Quickshell 后应核对 Qt 插件、QML 导入、Home Manager 提供的 `org.quickshell.desktop` 和 DMS IPC。若上游调整包装器，可移除该目录及对应的 PATH 替换，单独恢复标准启动方式。
  保持系统级同名主题仅含继承索引，避免 GTK 再次枚举整套 Papirus。升级后执行 `kdeglobals-injector` 更新当前变体，另一个变体在切换明暗时重新生成。
  缺少本地资源时使用 Papirus。核对 `~/.config/kdeglobals` 中的 `[Icons]` 和 `gsettings get org.gnome.desktop.interface icon-theme`。
- [Yazi 模板转换](../yazi/monetcraft.py) 在服务启动前处理社区模板。安装时校验可选的 `Fonts/yazi.tsv` 并将其纳入版本摘要。文件名和扩展名分别匹配，优先复用专属字形，再按原图标和 MIME 类型回退。未命中的规则保留原图，缺少码位表时跳过转换。
  安装器在 `~/.local/share/fonts/` 链接实心字体。用 `ghostty +show-face --string="$(printf '\U001005b3')"` 检查字体回退，
  重新打开 Yazi 检查目录和常用文件类型。

[`monetcraft.patch`](./warden/monetcraft.patch) 提供图标适配，[`screen-lifecycle.patch`](./warden/screen-lifecycle.patch) 处理显示器移除时的顶栏与锁屏壁纸取样。[`surfaces.patch`](./warden/surfaces.patch) 调整通知层级、媒体状态、快捷键面板和桌面电源菜单，保留键盘焦点与紧急通知提示。上述补丁只修改 QML，复用已有 DMS 程序。
公共符号和应用标志分表查找，未命中时保留原渲染路径。Chromium 托盘 ID 可能重复，产品名未命中时通过菜单中的「退出 QQ」动作识别 QQ。托盘报告 `NeedsAttention` 时使用应用提供的图标。在 Niri 下左击 QQ 或 Steam 时优先聚焦最近的同应用窗口。QQ 用菜单动作区分同名 Chromium 托盘，Steam 无窗口时调用 `steam://open/main`。验证时分别检查普通托盘和溢出菜单，右键仍打开原菜单。
Blueman 托盘按 `blueman-tray`、`blueman-active` 和 `blueman-disabled` 选择蓝牙、已连接和已关闭字形，同时识别 symbolic 变体。未知状态保留原图。
[通知图标补丁](./warden/notification-icons.patch) 保留显式图标、应用别名和可解析的主题图标，再查找 Material 名称和应用标识。无法识别的通知使用铃铛。升级后在独立会话用 `dms notify 'Screenshot+' 'Demo' --app 'Screenshot+' --icon screenshot_region` 验证横幅、分组和历史卡片。
更新时检查横竖工作区、托盘及其溢出菜单、启动器、输入法和通知，并核对变色后的前景对比度。

## 应用图标与启动器

托盘、工作区和启动器优先使用已映射的 MonetCraft 字形，缺失时沿用图标主题及应用原图。保留 DMS 自带的托盘着色选项。启动器分类选择实心样式，其他筛选控件仍保留描边。

检查运行时的 `systemctl --user show dms -p ExecStart -p DropInPaths`。若另有外壳覆盖文件，确认实际使用的 QML 也包含上述变更。

## 应用配色

- [Orca IDE](../harness/orca.nix) 使用纯数据主题。Matugen 生成 `~/.local/share/warden-orca`，首次生成后执行 `orca-ide plugin validate ~/.local/share/warden-orca` 和 `orca-ide plugin dev load ~/.local/share/warden-orca`。在 Orca 的外观设置中选「系统」，分别指定 Warden MD3E Light 和 Warden MD3E Dark。使用开发目录保留主题文件的更新能力。若客户端未检测到变动，执行 `orca-ide plugin dev reload ~/.local/share/warden-orca`。回退时选回原主题，再执行 `orca-ide plugin dev unload ~/.local/share/warden-orca`。

- [公共控件样式](../theme/controls/) 由 GTK 3、GTK 4 和 Qt Widgets 分别加载。GTK 在 Matugen 模板末尾追加样式，个人 `gtk.css` 保留对同目录 `noctalia.css` 的导入。Qt Quick、libadwaita 和自绘控件需单独核对。KDE 文件窗口继续用 WardenFiles。
  - [Qt 模块](../theme/qt.nix) 为 Qt 5 和 Qt 6 分别构建 [Warden 样式插件](../theme/controls/warden.cpp)。qt5ct 与 qt6ct 选择 Warden 并提供动态调色板。原生模式不设置全局 `QT_STYLE_OVERRIDE`，清空 `Interface/stylesheets`。Warden 以 Breeze 为基础，定制普通按钮、输入框、下拉框、步进器、标签页、表头、分组框、停靠标题、列表焦点和进度条着色。菜单、工具栏、勾选标记、滚动条和复杂布局沿用基类。普通无刻度滑块仅在启用时为圆形手柄补上强调色描边，增强对比时使用文字色。轨道和命中区域由基类决定。缺少 Breeze 或 Qt 5 进程没有程序名时，插件改用 Fusion 作为基类。
  - 搜索框、普通输入框和对话框操作按钮的目标高度分别为 40、36 和 38 逻辑像素，字体或应用布局可增大实际高度。Qt 对话框内带边框和清除按钮的输入框使用搜索框样式，表格行内编辑器保留原生布局。GTK 保留组合按钮和错误、警告状态，GTK 4 普通表单的独立危险按钮使用 `error_container` 和 `on_error_container`，增强对比时沿用原生配色。确认框的操作区保留原有危险色。
  - 明暗模式下分别用 Tab 检查焦点轮廓、按压圆角和禁用菜单项，确认复选框切换时标签不偏移。检查 GTK 开关和进度条、横纵滑块与滚动条两端，以及 Qt 拆分菜单、下拉箭头与步进按钮。GTK 覆盖式滚动条沿用原生收起行为。
  - GTK 4 跟随增强对比和减少动效偏好。Qt 6.10 起读取增强对比偏好，Qt 6.12 起读取减少动效偏好。Qt 5/6 也可按进程设置 `WARDEN_HIGH_CONTRAST=1` 或 `WARDEN_REDUCED_MOTION=1`。减少动效时关闭 Warden 按钮过渡，原生忙碌指示器保留进度反馈。
  - 切换后检查 `systemctl --user show-environment` 中的 Qt 路径和 qtct 平台主题。已启动的桌面进程可能仍向子程序传递旧的 Fusion 覆盖值。重新登录后检查 qt5ct 和 qt6ct 的风格选择以及菜单、输入框和弹窗。
  - 单进程对照可指定 `QT_STYLE_OVERRIDE=Breeze`。完整回退时将 [qt.nix](../theme/qt.nix) 中的 `native` 设为 `false`，切换 Home Manager 后重新登录，恢复 Fusion 和 [公共 QSS](../theme/controls/qt.qss)。
- **GTK 3** 由 DMS 配合 Matugen 切换主题。浅色使用 `adw-gtk3`，深色使用 `adw-gtk3-dark`。执行 `hms` 后对照 `dms ipc call theme getMode` 与 `gsettings get org.gnome.desktop.interface gtk-theme`，避免浅色对话框沿用深色主题的白字。
- [Codex Desktop](../codex/theme.nix) 通过 Matugen 生成两套原生主题。[同步脚本](../codex/sync-theme.py) 只更新 `~/.codex/config.toml` 中已选自定义强调色的明暗主题（`accentSource = "custom"`）。若需两套主题都跟随壁纸，在客户端分别选用自定义强调色。同步保留字体、对比度、窗口透明设置和额外语义色。本地客户端通过[窗口色板监听](../codex/warden-menus/palette.js)刷新已打开的自定义主题。升级客户端本身后需完全退出再打开。
- [编辑器主题](./dms-color-scheme.nix) 使用 DMS 的语法和终端色。VS Code 和 Antigravity 编辑器需先安装并选用 `NoctaliaTheme`。同步只更新已有扩展目录，保留图标主题。Antigravity 主应用另用自身的深浅主题种子。
- 验证时分别检查 Matugen 生成文件、应用实际选中的主题和运行中界面。单独验证时使用临时 HOME 和只含测试模板的配置，避免执行其他应用的钩子。

### 公共控件回归测试

[测试脚本](../../../scripts/test-toolkit.py) 需要 Python 3.11+、PyGObject、GTK 3/4 类型库、adw-gtk3、支持 XCB 的 Pillow、PyQt5/6、qt5ct/qt6ct 插件、Xvfb 和 Matugen。默认测试 Warden，使用当前会话的插件路径和 `~/.config/matugen/config.toml`。可用 `--controls` 指定另一版样式目录。构建后可在子 Shell 中对照三种样式。指定 `WARDEN_TEST_PROFILE` 时，测试会优先使用候选配置中的工具和插件，核对进程实际加载的 Warden 库，避免 Qt 5 通过 PATH 误加载已安装版。

```bash
(
  out=$(mktemp -d)
  echo "$out"
  export WARDEN_TEST_PROFILE="$PWD/result/home-path"
  config=result/home-files/.config/matugen/config.toml
  python3 scripts/test-toolkit.py --config "$config" "$out/normal"
  GDK_SCALE=2 QT_SCALE_FACTOR=1.5 python3 scripts/test-toolkit.py --config "$config" --width 380 "$out/scaled"
  WARDEN_HIGH_CONTRAST=1 WARDEN_REDUCED_MOTION=1 WARDEN_TEST_LARGE=1 \
    python3 scripts/test-toolkit.py --config "$config" "$out/contrast"
  for style in Breeze Fusion; do
    python3 scripts/test-toolkit.py --config "$config" --qt-only --style "$style" "$out/$style"
  done
)
```

完整测试在临时 HOME 中运行，向输出目录写入八张明暗模式主窗口截图和四张 Qt 复杂控件截图。GTK 测试包含日历和折叠面板。Qt 测试检查实际加载的样式链、双向布局下的点击区域、运行中调色板更新、表格编辑、弹出菜单、日历、时间输入、分组框、停靠面板和忙碌进度动画。GTK 使用 Xvfb，Qt 使用 offscreen。Wayland 窗口定位和应用自绘需另行验证。

## DMS 剪贴板

`Mod+B` 调用 `dms ipc call clipboard toggle`，顶栏使用内置的 `clipboard`。两者复用 DMS 的历史记录和列表组件。
`Mod+R` 保留给 Spotlight。剪贴板历史由 DMS 自行管理。

已有配置需同步检查 `~/.config/niri/dms/binds.kdl` 和顶栏布局。切换时先停用其他剪贴板监听器和插件入口，
再用 `dms cl config set --enable` 启用 DMS。用 `niri validate` 检查配置，实测打开、搜索、固定及退出后的焦点归还。

升级 DMS 时检查短文本、长文本和图片混排滚动时的缩略图复用，
以及明暗主题下的键盘选中、指针悬停和操作按钮。

## 验证

在仓库根目录执行 `home-manager build --flake .#dot@warden --no-write-lock-file`。
仅重排补丁时，可在相同锁文件下用以下命令比较当前代和候选代的界面。若当前代另有改动，需单独构建整理前的基线。

```bash
old=$(dirname "$(readlink -f "$HOME/.local/state/nix/profiles/home-manager/home-path/bin/dms")")/../share/quickshell/dms
new=$(dirname "$(readlink -f result/home-path/bin/dms)")/../share/quickshell/dms
diff -qr --exclude='*.orig' "$old" "$new"
```

离屏回归使用 PySide6 Essentials 6.10.2 和包内的 `qmlcachegen`。在仓库根目录构建候选代后执行以下命令。

```bash
python3 scripts/test-monetcraft-sync.py result/home-path/bin/kdeglobals-injector
python3 scripts/test-dms-icon-index.py result  # 使用 Node.js 比对明暗两套图标的逐文件与分组查询结果
ui=$(dirname "$(dirname "$(readlink -f result/home-path/bin/dms)")")
QT_SCALE_FACTOR=1 python3 scripts/test-warden-ui.py "$ui"
QT_SCALE_FACTOR=1.5 python3 scripts/test-warden-ui.py "$ui"
```

测试用临时宿主加载新旧组件，检查插件窄屏布局、键盘、设置重读与保存次数。宿主模拟 Quickshell 文件读取接口，走未安装图标包时的回退路径。真实字体加载、Wayland 弹窗和多屏焦点需在桌面验证。

应用后以 `systemctl --user status dms.service`、`niri validate` 和实际明暗主题切换验证。
