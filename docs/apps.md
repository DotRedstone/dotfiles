# 应用列表 (Applications)

本页记录了系统中常用应用的配置来源及其特定的使用建议。

## 通讯应用

- **QQ**: 
  - 包装版本: `pkgs.qq`
  - 参数: 强制启用 `--password-store=gnome-libsecret` 以支持密码记忆。
  - [QQ 窗口配色](../home/dot/qq/theme.nix)跟随 DMS 壁纸色板，保留蓝色强调色。启用与回退见 [Niri 窗口底色](desktop-niri.md#窗口底色)。
- **微信 (WeChat)**: 
  - 详情参见 [WeChat 专项说明](./wechat.md)。
- **Telegram Desktop** 使用官方客户端。Matugen 生成 `~/.config/telegram-desktop/themes/noctalia.tdesktop-theme`，需在客户端导入。重新生成后如需更新已选主题，再次导入即可。

## 生产力与开发

- **Codex Desktop、VS Code 与 Antigravity** 的取色和验证方法见[应用配色](../home/dot/desktop-shells/README.md#应用配色)。
  Codex 的会话和编辑菜单由 [Warden 菜单](../home/dot/codex/warden-menus/README.md)适配。更新应用包后需完全退出并重新启动。
  Antigravity 使用 `no-fhs` 和 GNOME 密钥环。升级后检查启动器的可执行文件路径，确认上游已适配 `antigravity-app` 后可移除[兼容分支](../home/dot/antigravity/default.nix)。
- **Zen** 是默认浏览器，`Mod+W` 打开 Zen。Chrome 与 Camoufox 独立安装。
- [Camoufox](../home/dot/camoufox/default.nix) 管理器监听 DMS 色板。通过管理器或 `camoufox-profile` 打开浏览器时，若配置目录没有个人 `chrome/userChrome.css`，则链接到 `~/.config/camoufox/warden.css`。工具栏和菜单复用 Zen 的两套 Matugen 色板，壁纸更新后重新打开该浏览器实例即可读取新色板。自定义样式可用普通文件替代此链接。
  [界面样式](../home/dot/zen-browser/theme.nix)读取 [Matugen 双模式配色](../home/dot/zen-browser/colors.css.template)。侧栏、搜索以及网页、侧栏、标签页和输入框的右键菜单共用双模式色板，选中项和按钮跟随壁纸色。网页使用 Dark Reader 的系统自动化模式，站点例外在扩展内维护。系统深色且扩展采用动态暗色时，`userContent.css` 从 Matugen 的 `zen-userContent.css` 读取底色、文字和强调色，调整常见中性背景、黑色正文、选区和普通正文链接。换壁纸后完全退出再打开 Zen。扩展升级后检查 `data-darkreader-scheme` 和 `--darkreader-background-ffffff`，移除这段规则即可恢复扩展自身配色。
- **Chrome**: 
  - 已通过 `modules/system/chrome.nix` 注入企业级管理策略（如禁用部分隐私追踪）。

## 工具与媒体

- **Yazi**: 
  - 命令行文件管理器。在 Shell 中通过别名 `y` 启动，支持退出时自动切换目录。
- **Zathura**: 基于键盘驱动的 PDF 阅读器。
- **Prism Launcher**: Minecraft 启动器，持久化路径已配置。
- **MangoHud**: 游戏性能监测层，常用于 Steam 应用。

## 系统实用工具

- **Remmina** 的[启动入口](../home/dot/remmina/default.nix)默认使用 `GTK_IM_MODULE=fcitx`，避免连接表单重复提交中文和拼音。Home Manager 用 `remmina-applet.desktop` 的 `Hidden=true` 关闭登录自启，手动启动仍可使用托盘。专用 [GTK 3 模块](../home/dot/remmina/theme.c)跟踪 Matugen 配色文件。验收时在空白配置中启动托盘，切换明暗后打开退出确认框并取消。升级后可在没有活动连接时完全退出托盘，用 `GTK_IM_MODULE=wayland remmina` 对照测试。依次填写名称、分组、标签、服务器和用户名，检查空格选词和回车提交拼音是否各写入一次。
- **Dolphin** 和 KDE 文件选择器共用 [控件样式](../home/dot/dolphin/theme/files.qss)及 Matugen 色板。侧栏书签只在缺失时初始化。[Qt 样式插件](../home/dot/dolphin/theme/warden.cpp)负责菜单、位置栏内距、文件类型下拉框和 F7 目录树。未选中设备的容量条使用主题主色，沿用 KIO 的高占用警告。升级 Qt 或 KIO 后检查二级菜单、清除按钮、展开箭头和设备弹出按钮。
  登录预热由[应用清单](../home/dot/app-prewarm/apps.nix)统一调度。`warden-dolphin-prewarm.timer` 触发一次低优先级的 KDE 应用和服务索引检查。预热程序与 Dolphin 共用 Qt 包装环境和数据目录，由 KSycoca 按需更新索引。检查结果见 `journalctl --user -b -u warden-dolphin-prewarm.service`。服务退出后无需常驻，预热失败时 Dolphin 仍可自行更新索引。
  `warden-dolphin-standby.timer` 另行准备一个隐藏的 Dolphin 主窗口。`Super+E` 和 Niri 下无参数的 `dolphin` 通过[待命接口](../home/dot/dolphin/standby.h)显示窗口。服务通过 `ExecReload` 异步补充空位，连续启动时保留正在准备的窗口。指定路径、`--select`、`--new-window` 和 `--daemon` 保持原有行为。待命窗口尚未就绪或接口超时时，启动器直接新开窗口。
  运行 `systemctl --user stop warden-dolphin-standby.{timer,service}` 可在当前会话停用待命，已显示的窗口不受影响。运行 `systemctl --user start warden-dolphin-standby.service` 可立即恢复。升级 Dolphin 后需验证待命期间没有可见窗口，按键后窗口获得焦点，连续启动和外部文件定位正常。
- 外部应用定位文件时，[Dolphin 包](../home/dot/dolphin/packages.nix)优先请求原生窗口激活。Niri 下若 100 毫秒后仍未聚焦，只在接收进程对应唯一 Dolphin 窗口且没有模态对话框时切换焦点。升级后应跨工作区检查 `ShowItems` 和 `ShowFolders`。
  [WardenFiles](../home/dot/dolphin/theme/warden.cpp) 在 Breeze 上绘制侧栏和图标选区，配色变化后重新加载样式表。
  升级 KDE 后检查侧栏、图标视图、键盘焦点和开窗期间的明暗切换。若有兼容问题，可在[启动配置](../home/dot/dolphin/packages.nix)的两个入口移除 `-style WardenFiles` 和 `-stylesheet` 及其参数，回到原生 Breeze。
  `xdg-mime query default inode/directory` 检查目录关联。通过 Portal 打开、保存或选择目录时，检查
  `systemctl --user cat plasma-xdg-desktop-portal-kde.service` 是否加载 Warden 配置。应用自绘的对话框独立于 Portal。

相关链接：
- [微信集成](./wechat.md)
- [终端 (Ghostty)](./terminal-ghostty.md)
- [编辑器 (NixVim)](./editor-nixvim.md)
