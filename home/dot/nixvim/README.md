# NixVim 模块

`default.nix` 只组合 NixVim 的原子模块。这里是 Nix 声明式 Neovim 配置的唯一来源；
不要再添加 Lua 配置目录或恢复旧的单体插件表。

| 范畴 | 文件 |
| --- | --- |
| 启用、编辑器别名与基础依赖 | `core.nix`、`packages.nix` |
| 通用行为 | `options.nix`、`autocmds.nix`、`diagnostics.nix` |
| 独立只读预览与桌面入口 | `preview.nix` |
| 快捷键、项目目录与布局 | `keymaps.nix`、`workspace.nix` |
| 桌面色、语义色、插件高亮与状态栏 | `colors.lua.template`、`palette.lua`、`colorscheme.nix`、`bars.nix` |
| 启动页与山景像素色阶索引 | `plugins/dashboard.nix`、`plugins/lake.txt`（88 × 32） |
| 选择器与浮窗装饰 | `plugins/editor.nix`、`plugins/ui.nix` |
| 插件分类 | `plugins/default.nix` 与 `plugins/*.nix` |

插件新增或调整要放进现有最贴近的分类；只有新类别确实独立时才新建一个
`plugins/<category>.nix` 并在 `plugins/default.nix` 导入。键位优先归属
`keymaps.nix`，不要将无关键位塞进插件文件。

在仓库根目录执行 `home-manager build --flake .#dot@warden`。构建完成后用
`nix shell nixpkgs#bubblewrap -c scripts/test-nixvim.sh ./result` 在隔离目录中检查
项目定位、搜索范围、选择器布局、圆角色值、LSP、保存、标签和大文件行为。省略 `./result` 时检查当前 Home Manager 世代。

`palette.lua` 由 Nix 嵌入完整编辑器与只读预览。修改语法或功能色时在此维护映射，插件专用高亮留在 `colorscheme.nix`。测试覆盖无桌面缓存、浅色和旧版单色模板，检查诊断、搜索、行号的对比度及跨插件的颜色一致性。

脚本在临时目录中测试 ShellCheck 去重、JSON/YAML 规则按需加载、文本编辑和跨文件替换。CodeDiff 测试使用临时 Git 仓库，分别检查工作区、文件、单行和单次提交的视图，并核对 HEAD 和未暂存内容。脚本还会在 Neovim 内置终端中检查预览期间的文件删除、替换、重读和转入编辑。
交互回归时用 `nview README.md` 测试搜索、退出以及按 `e` 进入编辑后的光标位置。
日常操作见 [编辑器指南](../../../docs/editor-nixvim.md)。
