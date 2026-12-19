# Warden 的 DMS 主题

`dms.service` 随图形会话启动，负责通知、顶栏和 Matugen 调色板。Clavis 是独立的备用外壳，
切换方法见[桌面外壳](../home/dot/desktop-shells/README.md)。切到 Clavis 后，应用沿用最后一次生成的配色。

## Warden MD3 布局

应用 Home Manager 后，`dms.service` 首次启动时用 [布局预设](../home/dot/desktop-shells/warden/layout.json)
生成 `~/.config/dms/config.d/90-warden-md3.json`。运行 `warden-md3 status` 可查看状态和路径。
DMS 设置面板可以继续编辑该文件，之后的启动和 Home Manager 更新都保留本地调整。

- 左侧放启动器、工作区和当前窗口，中间放时钟和天气，右侧放托盘、输入法、通知和系统状态。
  预设只调整第一条启用的普通顶栏，沿用屏幕分配、自动隐藏和第三方插件。只有侧栏、底栏或独立岛时，保留原栏位与框架，仍应用公共样式和控制中心。
- 控制中心用两列排布网络、蓝牙、勿扰和夜灯。打开时使用主色胶囊，关闭时使用圆角矩形。
  下方是亮度、音量、媒体卡片和快捷操作。点铅笔可调整位置和大小。
- 初始主题为 Dynamic，固定种子为空，取色方案和深浅模式沿用个人偏好。媒体卡片显示专辑封面，
  默认关闭封面取色和封面背景。更换壁纸后，可在顶栏启动器、已开启的开关和应用里核对颜色。

DMS 按文件名顺序覆盖同名顶层设置。布局片段保存整组顶栏、控制中心和仪表盘选项，
原有 `settings.json` 保留。若另有排序更靠后的片段定义同一项，以后者为准。

### 社区插件和公共组件

Warden UI 在 DMS 原有导入路径中提供统一样式。新版插件通过 `qs.DCommon.Widgets` 使用，
旧版 `qs.Widgets` 的 `Dank*` 组件继承同一实现。插件设置项也沿用这套控件。
桌面和插件通过 `Theme` 与 `Style` 共享壁纸色板、文字与图标字重、圆角、选中态和按压反馈。
插件自行绘制的图形、硬编码颜色和显式覆盖的属性由插件维护。

已有三段浮岛配置会自动启用公共样式，无需重置布局。打开 DMS 的 **设置 → 界面样式 → Warden UI**，
也可以在设置里搜索 `Warden`、`浮岛` 或 `莫奈`。调整后直接观察当前窗口、顶栏和插件的变化。

| 选项 | 作用 |
| --- | --- |
| 统一桌面和插件样式 | 关闭后保留顶栏和控制中心布局。手动设置时对应 `wardenUiEnabled` |
| 选中项配色 | 标签、菜单、滑块跟随壁纸色板中的主色、辅色或第三色，同时切换对应的前景色 |
| 加粗标签和图标 | 切换控件的默认字重，保留用户字体与插件显式指定的字重 |
| 顶栏浮岛不透明度 | 仅在有 Warden 浮岛时显示，范围为 60% 到 100%，默认 97% |

插件的长标题会为右侧操作留出空间，窄窗口的选择项会将标签放到下拉框上方。
键盘可用空格切换开关、方向键微调滑块，输入文本后按回车或移出焦点保存。
构建方式和验证范围见[桌面模块](../home/dot/desktop-shells/README.md#维护-warden-ui)。

### 切回原布局

先停止 DMS，防止设置面板在切换时回写。关闭操作将文件保留为 `.json.disabled`，
后续启动不会自动启用。把下面的 `off` 换成 `on` 可恢复上次编辑的 Warden 布局。

```bash
systemctl --user stop dms
warden-md3 off
systemctl --user start dms
```

回退到没有这个预设的旧版 Home Manager 前，也先关闭布局。若旧版已生效且没有
`warden-md3` 命令，先停止 DMS，将上面的 JSON 文件移出 `config.d`，然后启动 DMS。

## 谁生成哪些文件

DMS 将内置模板与 `~/.config/matugen/config.toml` 合并。输入文件随 Nix 配置发布，
输出写入用户目录。修改仓库中的模板后重新应用 Home Manager，再让 DMS 重新生成配色。

| 来源 | 应用或输出 |
| --- | --- |
| DMS 内置模板 | Niri 的 `dms/colors.kdl`、GTK 3/4 的 `dank-colors.css`、Qt 5/6 的 `colors/matugen.conf` |
| DMS 内置模板 | Ghostty 的 `dankcolors`、Kitty 的 `dank-theme.conf`、Zen 的 `dms/zen.css`、Pywalfox、DMS 编辑器扩展 |
| [用户模板](../home/dot/desktop-shells/dms-templates.nix) | Starship、Zellij、NixVim、Lazygit、OpenCode、[Fcitx5](./fcitx5-dms.md)、Chrome、Dolphin、Zen 额外变量 |
| [应用模板目录](../home/dot/desktop-shells/templates/) | btop、Cava、Telegram、Obsidian、OBS、Zathura、Yazi 和 Antigravity 配色 |
| [Antigravity 同步](../home/dot/desktop-shells/dms-color-scheme.nix) | 仅在用户已有配置时同步深浅色和种子颜色 |

## 首次切换

1. 在 Warden 应用系统配置和 Home Manager 后，退出桌面重新登录。DMS 的设置和状态目录已持久化。
   激活脚本更新 GTK 导入，迁移 Fcitx5、btop、Yazi 中已知的旧主题选择。自选主题不强制替换。
2. 在 DMS 主题设置里确认开启内置模板、用户模板与启动时生成。对应设置为
   `runDmsMatugenTemplates`、`runUserMatugenTemplates` 和 `generateThemeAtStartup`。
   如果以前关过单个应用的内置模板，也要重新启用。切换一次深浅色即可测试。
3. VS Code 可用 `code --install-extension ~/.local/share/dms/dms-theme.vsix` 安装随 DMS
   提供的扩展，选择 **Dynamic Base16 DankShell** 后再触发一次渲染。其他兼容编辑器可用
   “从 VSIX 安装”。DMS 检测到可写的扩展目录后更新配色，Home Manager 不覆盖编辑器的个人设置。
4. Telegram 在客户端中导入 `~/.config/telegram-desktop/themes/dms.tdesktop-theme`。
   OBS 重启后在 Yami 的样式中选择 DMS。Obsidian 在已登记、在线且使用默认配置目录的仓库中
   写入 `.obsidian/snippets/dms.css`，在外观设置中启用一次。手动关闭旧片段可避免样式叠加。
5. Chrome 正在运行时跳过写入，见[浏览器主题说明](../home/dot/chrome/theme/README.md)。
   旧外壳的缓存、插件、持久化数据和个人设置不会被迁移脚本清空。

## 验证

```bash
desktop-shell status
systemctl --user status dms.service --no-pager
journalctl --user -u dms.service -b --no-pager -n 60
niri validate
```

打开 Ghostty，切换一次深浅色，检查 Niri 的焦点边框、GTK 应用、Qt 应用和输入法候选框。
如果只有个别程序未刷新，先确认应用实际选中的主题和 DMS 的应用开关。
原来依赖旧外壳的面板插件不再加载。Mihomo 仍可用[本机命令](./mihomo.md)控制，
[屏幕时间](./screen-time.md)和模型用量统计仍可独立运行。

## 新增模板

优先复用 DMS 内置目标，避免多个模板写到同一路径。自定义模板使用 MD3 的
`surface`、`on_surface`、`primary`、`on_primary` 等语义角色。不要提交渲染结果。
以下检查只向临时目录渲染，不运行应用钩子。

```bash
nix eval --no-write-lock-file --raw '.#homeConfigurations."dot@warden".config.xdg.configFile."matugen/config.toml".text' |
  nix shell --inputs-from . nixpkgs#matugen -c python3 scripts/check-desktop.py
python3 scripts/test-dms-migration.py
python3 scripts/test-warden-md3.py
```
