# 编辑器 (NixVim)

本系统通过 [NixVim](https://github.com/nix-community/nixvim) 声明式配置 Neovim。插件、快捷键和配色分别由 `home/dot/nixvim/` 中的模块维护。

## 核心快捷键 (Leader = Space)

### 文件与系统
| 按键 | 功能 |
| :--- | :--- |
| `<leader>e` | 切换 Snacks 文件树 |
| `<leader>ff` / `<leader>fg` | 用 Snacks 查找文件 / 搜索文本 |
| `<leader>fF` / `<leader>sG` | 用 Telescope 查找文件 / 搜索文本 |
| `H` / `L` | 切换到上一个 / 下一个缓冲区 |
| `<leader>fr` | 查看最近打开的文件 |
| `<leader>w` | 保存文件 |
| `<leader>q` | 退出 |

### 代码与 LSP
| 按键 | 功能 |
| :--- | :--- |
| `gd` | 跳转至定义 (Goto Definition) |
| `gr` | 查看引用 (References) |
| `K` | 悬浮显示文档 (Hover) |
| `<leader>ca` | 执行代码操作 (Code Action) |
| `<leader>cf` | 格式化当前文件 |
| `<leader>rn` | 变量重命名 |
| `s` | 启动 Flash 快速跳转 |

### Git 协作
| 按键 | 功能 |
| :--- | :--- |
| `<leader>gg` | 启动 Lazygit |
| `<leader>ghs` | 暂存当前 Hunk |
| `<leader>ghr` | 重置当前 Hunk |

## 核心插件

- **界面**由 MD3E 标签栏、Lualine 状态栏、Noice 命令行和 Which-key 按键提示组成。
- **导航与会话**使用 Snacks 文件树、选择器和通知，另有 Telescope 搜索、Flash 跳转和 Persistence 会话恢复。
- **编码**: `treesitter` (高亮), `lsp` (LSP 支持), `conform-nvim` (格式化), `lint` (诊断), `blink-cmp` (补全)。
- **AI**: `copilot-lua` & `blink-copilot`。

## 配色方案

MD3E 标签栏可点击切换缓冲区。当前标签页有两个及以上普通编辑窗口时，各窗口上方显示父目录和文件名。标签栏和分屏标题由 [colorscheme.nix](../home/dot/nixvim/colorscheme.nix) 绘制，Bufferline 专用的固定和批量关闭快捷键已移除。

DMS 通过 Matugen 渲染 NixVim 的配色模板。切换 Home Manager 后，若调色板仍为旧版，可在 DMS 中重新应用配色，再切回 Neovim。
- [DMS 模板入口](../home/dot/desktop-shells/user-templates.toml)读取 `~/.dotfiles/home/dot/nixvim/colors.lua.template`，独立工作区中的模板需合入该目录后才会参与渲染。
- 渲染路径: `~/.cache/nvim_colors.lua`
- 启动、重新获得焦点或在编辑器内保存调色板时，按 `base` 的亮度选择 Latte 或 Mocha。调色板未变化时跳过重载。

相关链接：
- [DMS 视觉系统](./dms.md)
- [终端 (Ghostty)](./terminal-ghostty.md)
