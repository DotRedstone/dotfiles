# Niri 桌面配置

Niri 是 Warden 的窗口管理器。主配置位于
[`home/dot/niri/config.kdl`](../home/dot/niri/config.kdl)；外壳专用快捷键由
[`desktop-shells`](../home/dot/desktop-shells/README.md) 维护。

## 启动与桌面外壳

登录界面使用 [Warden Live](../modules/system/desktop/warden-live/README.md)。SDDM 使用 X11 显示登录界面，选定的 Niri 会话仍使用 Wayland。
登录页的中文标签使用 Sarasa UI SC，英文使用 Maple Mono NF，小图标按画布缩放后的尺寸加载。
[SDDM 配置](../modules/system/desktop/sddm.nix) 通过 Xsetup 同时设置 X 资源和根窗口指针，
使用 48 像素的 Bibata，不影响登录后的桌面设置。

Niri 的 `spawn-at-startup` 同步 D-Bus/systemd 环境并启动 `xembedsniproxy`。
用户级 `dms.service` 启动 DMS 2。外壳快捷键由 `dms/binds.kdl` 提供，
排查时同时检查 Niri 主配置与该文件。沿用 `noctalia.kdl` 文件名的颜色片段由 Matugen 生成。

## 全局视觉规范

- 窗口圆角半径为 20 个逻辑像素。裁切沿用 Niri 的抗锯齿处理，焦点环不填充窗口背面。
- Niri 不再统一降低窗口和顶栏的不透明度，也不强制背景模糊。应用内透明度、DMS 弹窗和阴影由各自的主题控制。
- 平铺和浮动窗口保留 1 个逻辑像素的边框。失焦时使用 Matugen 的 `on_surface` 色，不透明度为 20%。聚焦时边框与 3 个逻辑像素的焦点环共用主色，总宽度为 4 个逻辑像素。工作区、概览和窗口移动采用弹簧动效，调整尺寸采用临界阻尼。
- `Mod+Tab` 概览以 57% 的比例显示工作区。外圈使用 [Matugen 模板](../home/dot/desktop-shells/dms-templates.nix) 的 `surface_container_highest` 实色，阴影使用 14% 不透明度的 `shadow` 色，随壁纸和明暗模式更新。
- 开窗从至少 92% 的尺寸上移淡入，关窗在 145 ms 内下移淡出。大窗口限制缩放距离，静止后不依赖动画着色器。恢复原生缩放时删除 `window-open` 和 `window-close` 中的 `custom-shader`。执行 `niri validate` 后热加载，并在日志中检查着色器是否编译成功。
- **原则**: 禁止为了解决单个应用（如微信）的显示问题而降低全局视觉质量。

## 快捷键面板

`Mod+Slash` 与 `Mod+Shift+Slash` 共用 DMS 的 Niri 快捷键面板。可搜索、按分类浏览或按 Esc 关闭。Niri 启动时跳过内置提示。DMS 不可用时，可执行 `niri msg action show-hotkey-overlay` 打开原生提示。

## Alt+Tab 窗口切换

按住 Alt 并按 Tab 显示最近使用的窗口，Shift+Tab 反向切换，松开 Alt 确认，Esc 取消。
顶部胶囊显示当前范围。按 S 循环切换，A、W、O 分别选择全部窗口、当前工作区和当前屏幕。

- [主配置](../home/dot/niri/config.kdl) 的 `recent-windows` 控制预览大小、延迟和圆角，颜色沿用 Matugen 的高亮色。修改后执行 `niri validate` 并检查热加载结果。
- [系统模块](../modules/system/desktop/niri.nix) 为固定版本的 Niri 应用 [绘制补丁](../modules/system/desktop/niri-mru.patch)，负责范围胶囊和选中窗口底色。更新后需进入新的 Niri 会话，使用 `niri msg version` 和实际界面核对。单独回退时从补丁列表移除 `niri-mru.patch`。

## 窗口底色

[窗口底色补丁](../modules/system/desktop/niri-surface-colors.patch)为裁切中的窗口增加
`surface-color "原色" "目标色"` 规则，每个窗口最多使用九对颜色。未匹配窗口沿用原绘制流程。
[QQ](../home/dot/qq/theme.nix) 与[微信](../home/dot/wechat/theme.nix)按各自的应用 ID
声明原始 RGB 到颜色角色的映射。蓝色和绿色强调色不参与映射。

- QQ 启用 `flatOnly`。深色主窗口的侧栏与聊天区共用底色，标题栏、搜索框和选中行
  使用 `regions` 中的 `top`、`side` 横条检测，避免用主背景的高度要求过滤短行。
- 微信深色模式也启用 `flatOnly`。列表和选中行仅在侧栏使用 `side` 检测，以减少同色气泡误染。
  公众号正文、卡片的三种灰色单独使用
  `content` 检测。此规则按微信应用 ID 和色块形状匹配，其他页面的同色区域也可能命中。
  浅色引用按钮和输入框阴影共用背景灰阶，因此浅色映射为空，不生成规则。

区域检测仅对命中的不透明像素采样，检查近邻、横纵跨度和相邻灰阶。窗口宽度不足
320 或高度不足 240 逻辑像素时跳过区域检测，外部纹理也跳过。精确换色仍按原规则处理。
采样无法识别图片边界。与底色相连的图片、宽色带或大块纯色可能被误染，文字密集处也可能漏染。
升级后分别检查登录页、主窗口、按钮悬停、图片边缘、滚动和缩放。全屏和独立弹窗不保证着色。

[主题模块](../home/dot/theme/surface-colors.nix)在图形会话启动和 DMS 色板变化时调用
[配色脚本](../home/dot/theme/surface-colors.py)。脚本用运行中的 Niri 校验规则，
再原子更新 `~/.config/niri/warden-surface-colors.kdl`。旧版无法解析区域规则时只保留
允许逐色替换的颜色。QQ 和微信均禁止逐色回退，旧版仅生成注释。应用 Home Manager 和系统配置后需注销并
重新登录 Niri，锁屏解锁不会更换进程。用 `systemctl --user show niri.service -p MainPID -p ExecMainStartTimestamp`
核对启动时间，并检查深色规则中的 `region="top"` 和 `region="content"`。检查监听和重新生成可执行以下命令。

```bash
systemctl --user status warden-surface-colors.path
systemctl --user start warden-surface-colors.service
niri validate
```

使用 `python3 scripts/test-surface-colors.py /path/to/niri` 在临时目录验证深浅色切换。
测试仅支持逐色替换的版本时追加 `--legacy`，支持平坦检测但不支持区域属性时追加
`--flat-only`。规则校验不覆盖 GPU 绘制。

单独停用应用时，移除该应用的 `./theme.nix` 导入并重新应用 Home Manager，再重新生成并校验。
只停用公众号换色时移除微信 `regions` 中的 `content` 项和对应的三种灰色映射，保留 `side` 项。

回退到不支持区域属性的 Niri 时，微信侧栏也可能产生不兼容规则。先停用 [QQ](../home/dot/qq/default.nix) 和[微信](../home/dot/wechat/default.nix) 两处 `./theme.nix` 导入，按[部署流程](./desktop-integration.md#部署与回退)应用用户配置，再运行上面的生成命令。检查 `~/.config/niri/warden-surface-colors.kdl` 中没有 `surface-color-flat` 和 `region=`，用目标版本的 `niri validate -c ~/.config/niri/config.kdl` 验证。
若目标完全不支持换色，还需先在[主配置](../home/dot/niri/config.kdl)注释 `include "./warden-surface-colors.kdl" optional=true`。可选文件存在时仍会被解析。

## 核心快捷键（Mod = Super/Win 键）

下表列出仓库默认值。已有 DMS 个人绑定可能保留，以实际加载的配置为准。

### 应用启动与系统

| 按键 | 功能 |
| :--- | :--- |
| `Mod + Return` | 通过 D-Bus 请求 Ghostty 新建窗口，调用失败时启动[可复用的终端实例](./terminal-ghostty.md#终端启动) |
| `Mod + W` | 取回 [Zen 待命窗口](../home/dot/app-prewarm/README.md)，未待命时照常启动 |
| `Mod + E` | 打开 Dolphin 窗口，长按连续开窗，触发间隔至少 230 ms |
| `Mod + Space` | 切换 Fcitx5 输入法 |
| `Mod + R / N / B / I / P` | 当前外壳的启动器、通知、剪贴板、桌面中枢、电源菜单 |
| `Mod + Shift + N` | 当前外壳的控制中心 |
| `Mod + Slash` | Niri 快捷键面板 |

### 窗口管理

| 按键 | 功能 |
| :--- | :--- |
| `Mod + Q` | 关闭当前窗口 |
| `Mod + F` | 切换列最大化 |
| `Mod + Shift + F` | 切换全屏 |
| `Mod + Alt + F` | 列居中 |
| `Mod + H / L` | 向左/右切换列 |
| `Mod + J / K` | 向下/上切换窗口 |
| `Mod + Shift + H / L` | 向左/右移动列 |
| `Mod + Shift + J / K` | 向下/上移动窗口 |
| `Mod + - / =` | 缩小/放大窗口宽度 |

## 截图与文字识别

| 按键 | 用法 |
| --- | --- |
| `Mod + Shift + W` | 使用 Niri 截取当前聚焦窗口。 |
| `Mod + Shift + S` | 调用 DMS `screenshotPlus` 区域截图标注。 |
| `Mod + Shift + P` | 由 `dms/binds.kdl` 单独绑定，初始配置调用 `dms screenshot`。安装 DMS Screenshot 并添加顶栏组件后可改用 `dms ipc call widget toggle dmsScreenshot` 打开面板。 |
| `Mod + Shift + A` | 选择当前画面的区域并复制到剪贴板，不冻结画面。 |
| `Print` | 截取当前桌面并复制到剪贴板。多屏时包含整个桌面。 |
| `Mod + Shift + O` | 选择区域，用本地 Tesseract 识别简体中文和英文，并将文字复制到剪贴板。取消选择不会改动剪贴板。 |

### 长内容

网页长截图使用 Zen Browser 的页面截图：在网页内按 `Ctrl + Shift + S`，选择
“保存完整页面”，再复制或下载图片。此操作针对网页，不保证页面内独立滚动区域、
动态加载内容或其他应用的长视图完整；保存后检查图片的顶部、中部和底部。
参考 [Zen 快捷键](https://docs.zen-browser.app/user-manual/shortcuts) 与
[Firefox 页面截图说明](https://support.mozilla.org/en-US/kb/take-screenshots-firefox)。

当前没有任意应用通用的滚动长截图快捷键。Niri 和 `grim` 捕获已显示的画面；
文档和 PDF 优先使用应用自身的导出或打印功能，终端内容优先保存文本日志。
无导出功能的视图可分段保存可见画面，并检查各段是否覆盖所需内容。

OCR 通过管道在本机处理截图，不写入 PNG 临时文件；当前快捷键使用声明式的
中英 Tesseract 语言包。

### 工作区

| 按键 | 功能 |
| :--- | :--- |
| `Mod + 1..0` | 切换至工作区 1..10 |
| `Mod + Alt + 1..0` | 将窗口移至工作区 1..10 |

相关说明见 [桌面外壳](../home/dot/desktop-shells/README.md) 和 [输入法配置](./fcitx5-rime.md)。
