# 编辑器 (NixVim)

本系统通过 [NixVim](https://github.com/nix-community/nixvim) 声明式配置 Neovim。插件、快捷键和配色分别由 `home/dot/nixvim/` 中的模块维护。

## 核心快捷键 (Leader = Space)

### 文件与系统
| 按键 | 功能 |
| :--- | :--- |
| `<leader>e` | 切换文件浏览器 (Explorer) |
| `<leader>f f` | 查找文件 |
| `<leader>f g` | 搜索文本 (Grep) |
| `<leader>f r` | 查看最近打开的文件 |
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

- **UI**: `lualine`, `bufferline`, `neo-tree`, `noice` (消息美化), `which-key`。
- **功能**: `telescope` (搜索), `flash` (导航), `snacks` (综合工具集), `persistence` (会话恢复)。
- **编码**: `treesitter` (高亮), `lsp` (LSP 支持), `conform-nvim` (格式化), `lint` (诊断), `blink-cmp` (补全)。
- **AI**: `copilot-lua` & `blink-copilot`。

## 配色方案

DMS 和 Noctalia 共用 NixVim 的配色模板。
- 模板文件: `home/dot/nixvim/colors.lua.template`
- 渲染路径: `~/.cache/nvim_colors.lua`
- 启动、重新获得焦点或在编辑器内保存调色板时，按 `base` 的亮度选择 Latte 或 Mocha。调色板未变化时跳过重载。

相关链接：
- [Noctalia 视觉系统](./noctalia.md)
- [终端 (Ghostty)](./terminal-ghostty.md)
