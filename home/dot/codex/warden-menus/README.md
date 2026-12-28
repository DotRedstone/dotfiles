# Warden 菜单

在 [Codex 桌面模块](../default.nix)中为社区版单独启用 `warden-menus`。应用内部的右键入口优先使用已有 Radix 组件，复用原始项目、子菜单和回调。点击菜单沿用客户端选择的渲染路径。

[编辑菜单](./edit.js)只在客户端本地顶层页面处理已知文本操作。显示层使用隔离环境和封闭的 Shadow DOM，接收操作编号、可用状态和坐标。菜单关闭后，由原有客户端回调执行用户选中的操作。外部网页、子框架、图片、拼写建议和未知操作继续使用原生菜单。两套菜单共用 [样式表](./menu.css)，随 Codex 的界面颜色和强调色变化。

[窗口色板监听](./palette.js)只监听 Matugen 生成的 codex-palettes.json。桌面主进程将通过校验的颜色通知已有窗口，跳过系统管理、非自定义主题和待写入的设置。文件持久化仍由[同步脚本](../sync-theme.py)负责。测试时使用隔离的用户目录，核对窗口无需重新打开就能更换背景与前景，且字体和非颜色选项不变。

升级时检查构建产物的 `opt/codex-desktop/.codex-linux/patch-report.json`。三处补丁都应各命中一次。运行 `node --test home/dot/codex/warden-menus/test.js`，再用临时会话检查项目、会话、编辑框、链接、子菜单、禁用项、Esc、键盘选择和边缘定位。若上游组件或打包接口变化，先将 `home.packages` 中的 `themedDesktop` 改回 `desktop`，重建 Home Manager 并完全退出再打开应用。
