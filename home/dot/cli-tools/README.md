# 终端工具与代码配色

[入口](./default.nix) 按职责导入模块。日常按键见[终端指南](../../../docs/terminal-ghostty.md)。

[code-colors.nix](./code-colors.nix) 在 Home Manager 激活时读取现有桌面色板，后续由 Matugen 的 `warden_code` 钩子刷新。[渲染器](./code-colors.lua) 与 NixVim 共用 [palette.lua](../nixvim/palette.lua) 的语义色，仅接受模板中的十六进制色值。生成文件位于 `~/.cache/warden-code/`，不要手动修改。新启动的工具读取最新色板。

- Bat、Yazi 的代码预览和 Delta 共用 Warden TextMate 主题。Yazi 的目录界面继续使用 Noctalia。首次切换前若 `~/.config/yazi/flavors/noctalia.yazi/tmtheme.xml` 已存在且未由 Home Manager 管理，先备份原件。
- Lazygit 默认用 Delta 显示差异，按 `|` 切换原生 Git 显示。暂存列保持绿色，工作区的修改用黄色，删除用红色。命令行 Git 的分页器、Difftastic 和暂存操作保持原有行为。
- fzf 和 ripgrep 从各自的包装程序读取配色；自定义 `RIPGREP_CONFIG_PATH` 优先。OpenCode 选择 `warden`，原有 `noctalia` 主题仍可选。

从仓库根目录执行 `scripts/test-code-colors.sh ./result` 检查构建产物。省略参数时检查当前世代。再在临时仓库分别从终端和 NixVim 的 `空格 gg` 打开 Lazygit，验证单行与整块暂存，检查 Yazi 和 `Ctrl+T` 预览。

回退时恢复相应的 Home Manager 世代、Lazygit 与 OpenCode 的 Matugen 模板及生成文件。确认旧世代解除 Yazi 语法主题链接后再放回备份。
