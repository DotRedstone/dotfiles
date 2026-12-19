# Niri 桌面配置

Niri 是 Warden 的窗口管理器。主配置位于
[`home/dot/niri/config.kdl`](../home/dot/niri/config.kdl)；外壳专用快捷键由
[`desktop-shells`](../home/dot/desktop-shells/README.md) 维护。

## 启动与桌面外壳

Niri 的 `spawn-at-startup` 同步 D-Bus/systemd 环境并启动 `xembedsniproxy`。
默认桌面外壳由用户级 `dms.service` 启动；`desktop-shell` 可在 DMS 2 与
Clavis Shell 之间切换。Noctalia 保留为独立按需服务，不属于该切换器。
外壳快捷键通过 `dms/binds.kdl` 动态切换；排查启动或快捷键时应同时检查
Niri 主配置与该文件。首次登录时，配色、快捷键、模糊和窗口规则文件可以暂缺。
`Mod + Shift + P` 只由当前外壳定义，生成绑定前可用 `Print` 截图。

## 全局视觉规范

- **圆角**: 窗口圆角半径 `20`。
- **透明度**: 全局默认不透明度 `0.80`。
- **特效**: 开启 `Blur`（2 passes）、`Xray` 及轻微 `Noise` 效果。
- **原则**: 禁止为了解决单个应用（如微信）的显示问题而降低全局视觉质量。

## 核心快捷键（Mod = Super/Win 键）

### 应用启动与系统

| 按键 | 功能 |
| :--- | :--- |
| `Mod + Return` | 启动 Ghostty (终端) |
| `Mod + W` | 启动 Zen Browser |
| `Mod + E` | 启动 Dolphin |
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
| `Mod + Shift + P` | 外壳截图快捷键；默认 DMS 2，具体绑定以当前 `dms/binds.kdl` 为准。 |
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

截图快捷键见下节。相关说明见 [桌面外壳](../home/dot/desktop-shells/README.md)、
[Noctalia 视觉系统](./noctalia.md) 和 [输入法配置](./fcitx5-rime.md)。
