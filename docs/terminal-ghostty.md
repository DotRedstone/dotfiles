# 终端 (Ghostty)

Ghostty 是系统的默认终端。选择它替代 WezTerm 的主要原因是滚动行为：WezTerm 只按整行滚动，且滚轮步长在近期版本已不是配置项；Ghostty 可通过 `mouse-scroll-multiplier` 让触控板按像素增量滚动。

## 默认终端

[默认应用模块](../home/dot/default-apps/default.nix) 为登录会话和 systemd 用户服务设置
`TERMINAL=ghostty`，并通过 `xdg-terminal-exec` 指定 Ghostty。DMS 的终端选项保持自动，
显式选择其他终端时会覆盖环境变量。Yazi、btop 等 `Terminal=true` 的桌面入口使用该设置。
在已有终端运行 `y` 或 `yazi` 时复用当前窗口，文件夹仍由 Dolphin 默认打开。

## SSH 兼容性

[OpenSSH 客户端配置](../home/dot/ssh/default.nix) 在本地 `TERM` 为 `xterm-ghostty` 时，
向远端声明 `xterm-256color`，避免远端缺少对应的 terminfo。
本地终端类型不变，tmux 等复用器的终端类型也保留。通用模式可能缺少部分下划线样式等扩展能力。

远端已安装对应的 terminfo 时，可用 `ssh -o "SetEnv=TERM=$TERM" host` 为单次连接保留原始类型。
用 `ssh -G host | grep '^setenv TERM='` 检查生效配置，无需建立连接。

## 核心特性

- **渲染后端**: 原生 Wayland + GPU 渲染，无额外开关。
- **字体栈**（与旧 WezTerm 配置一致）:
  1. `Maple Mono NF`
  2. `Noto Sans CJK SC` (中文回退)
  3. `Symbols Nerd Font Mono`
- **光标**: `bar` + 闪烁，`adjust-cursor-thickness` 用于调整竖线粗细。该值是在字体派生粗细上增减的像素数，不是绝对宽度。
- **窗口外观**: 无装饰、无标签栏、内边距 `10x8` 像素，对应旧配置的 `window_decorations = "NONE"`、`enable_tab_bar = false` 与 `1cell / 0.5cell` 内边距。

## 滚动

| 配置 | 含义 |
| :--- | :--- |
| `mouse-scroll-multiplier = precision:1` | 触控板等像素精度设备严格跟随像素增量，可停在行中间 |
| `discrete:3` | 滚轮每格 3 行，觉得快可调小 |
| `scrollback-limit-lines = unlimited` | 滚动历史不受行数限制（受 50MB 字节上限约束，自动压缩） |
| `scrollbar = system` | 显示滚动条，便于判断当前所处缓冲位置 |

## 核心快捷键

均为 Ghostty 默认键位，无需额外配置：

| 按键组合 | 功能 |
| :--- | :--- |
| `Ctrl + Shift + P` | 命令面板 |
| `Ctrl + Shift + N` | 新窗口 |
| `Ctrl + Shift + T` | 新建标签页 |
| `Ctrl + Shift + W` | 关闭标签页 |
| `Ctrl + Shift + C` | 复制（`mixed` 模式：程序启用鼠标上报时交由程序处理） |

## 与旧 WezTerm 配置的差异

- **无内置多路复用**：WezTerm 的 `ssh_domains` 与 mux server 在 Ghostty 中没有对应物。远程节点仍通过 `~/.ssh/config` 中的别名直接 `ssh <别名>` 连接，会话保持由 `zellij` 负责。
- **配色来源不变**：`ghostty_noctalia` matugen 模板由 `desktop-shells/dms-templates.nix` 生成，与 DMS 主题使用同一组颜色令牌，随壁纸动态同步。

## 维护原则

- **Live Reload**: `~/.config/ghostty/config` 通过 `mkOutOfStoreSymlink` 指向本仓库的 `home/dot/ghostty/config`，修改后新开窗口即生效，**无需**运行 `hms`。
- **配色同步**: 主题文件 `~/.config/ghostty/themes/Noctalia` 由 DMS 的 matugen 模板生成，不要手工编辑；颜色令牌在 `desktop-shells/dms-templates.nix` 中维护。生成后仅向当前用户已注册 `SIGUSR2` 处理器的 Ghostty 进程发送重载信号。
- **弹窗与短提示**：Ghostty 通过 `gtk-custom-css` 在重载时按顺序读取 GTK 4 的 `noctalia.css` 和[应用样式](../home/dot/ghostty/dialog.css)。Home Manager 安装的应用样式调整确认框遮罩和危险操作颜色，重载与复制提示使用主色容器和配对文字色。验收时在同一测试窗口切换明暗，核对重载提示和关闭图标，再打开关闭确认框并用 Esc 取消。
- **提示符**：[Starship 模板](../home/dot/starship/starship.toml.template) 为各段分别使用成对的背景和前景。浅色使用主色容器、中性面板和第三色容器。模式切换后，新提示符使用新色板，已输出的历史文字保持原色。
- **配置校验**: 改动后可用 `ghostty +validate-config` 验证，该命令会拒绝未知字段。

相关链接：
- [Noctalia 视觉系统](./noctalia.md)
- [密钥管理](./secrets-sops.md)
