# Warden 桌面集成与验收

从[仓库导航](./repository-map.md)选择部署目标。桌面的主要共享点是 DMS 补丁顺序、Matugen 颜色模板和正在使用的 Home Manager 世代。改动前先确定谁写入、谁加载、如何撤回。

## 改动归属

| 需求 | 主入口 | 需要联查 |
| --- | --- | --- |
| 外壳组件、控制中心、通知 | [DMS 打包顺序](../home/dot/desktop-shells/dms-package.nix) | [组件与布局](../home/dot/desktop-shells/README.md)、同一 QML 文件的前后补丁 |
| 已安装的社区插件 | [插件激活步骤](../home/dot/desktop-shells/dms-plugin-patches.nix) | 插件版本、工作区差异、单独回退。用户布局和插件检出独立于世代 |
| 动态色和公共控件 | [模板](../home/dot/desktop-shells/dms-templates.nix)、[GTK 与 Qt Widgets](../home/dot/theme/controls/) | 输入色板、生成文件、应用实际加载的样式 |
| 单一应用的兼容处理 | 对应的 [Home Manager 模块](../home/dot/README.md) | 优先用应用原生主题，其次用局部 CSS 或包装器。窗口换色仅限已验证的应用和区域 |
| 窗口、快捷键与登录界面 | [Niri 用户配置](./desktop-niri.md)、[系统桌面模块](../modules/system/desktop/) | 合成器补丁和 SDDM 属系统层。更换 Niri 二进制后需进入新会话 |

并行开发时，每项任务指定独立目录、基线提交、检查方法和回退点。由一位集成人维护共享入口和部署队列。交接时列明提交、仍未提交的文件、已测范围和未测项。合入前检查独有提交与差异，已结束的子任务释放执行会话，保留未合入的成果。

## 视觉约定

以 Android 原生 Material 3 Expressive 为参考，适配桌面键鼠和窗口尺寸。以下为 Warden 的本地验收目标。

- 先分清背景、容器和操作层。正文用 `on_surface`，强调和选中容器分别搭配对应的 `on_*` 前景。危险操作保留专用语义色和明确动词，取消操作使用低强调容器。图表、照片和输入法兼容回退单独检查。
- 同类操作沿用相同轮廓。GTK 独立文字按钮常态圆角 12、按下 8，常规对话框操作为 19 和 12。组合按钮保留拼接边。外壳遵循控件自身的形状令牌和用户圆角设置，应用例外见[终端确认框](./terminal-ghostty.md#关闭确认)。
- 分别检查默认、悬停、按下、选中、键盘焦点、禁用。用 Tab 从整卡移入内部开关再按空格，选中后仍应看清焦点。普通正文以 4.5∶1、可见焦点环与紧邻底色以 3∶1 为目标。尊重用户的高对比、关闭焦点环和减少动效设置。
- 同一组合成数据对照明暗两套配色、1× 与分数缩放。用中文长标题、窄窗和两屏检查截断、遮挡和焦点顺序。Qt Quick、libadwaita、自绘组件和 XWayland 输入法分别验收。主题不能改变默认按钮、Esc 取消、确认或认证行为。

## 按改动范围验证

在候选工作树根目录运行。新文件需对 Flake 可见。保留现有依赖锁，检查补丁顺序后再构建。

```bash
git status --short
git diff --check
python3 -IB scripts/audit-dms-patches.py
python3 -IB scripts/test-audit-dms-patches.py
home-manager build --flake .#dot@warden --no-write-lock-file --no-out-link
```

默认审计只读取 Go 和 UI 的单行补丁调用与统一差异文件头，并检查已知前置项和开关归属。多份补丁触及同一文件时，先核对上下文，再决定是否需要限制顺序。

升级时可用 GNU patch 离线重放。将 `UI_BASE` 指向候选版本已合入 DCommon、尚未应用 Warden UI 补丁的 `dmsBase/share/quickshell/dms`，运行 `python3 -IB scripts/audit-dms-patches.py --ui-base "$UI_BASE"`。有同版未打补丁的 Go 源码时可追加 `--core-base "$DMS_SRC/core"`。每个壁纸与检索开关组合均从独立临时副本开始，行偏移会提示，失败时按组合、接入行和差异块定位首个失效补丁。修复后重跑全部组合。更改调用写法、条件或前置关系时同步更新脚本和负例。

重放仅覆盖指定层的补丁。复制、替换和生成步骤仍需通过实际构建验证，未启用的分支需另行构建。

- 控制中心按[离屏验证](../home/dot/desktop-shells/warden/controls/README.md#离屏验证)对候选包的 `home-path/share/quickshell/dms` 使用 `--baseline`，避免重复打补丁。公共组件可单独构建 `.#warden-ui`。
- 公共控件按[应用配色](../home/dot/desktop-shells/README.md#应用配色)运行 `scripts/test-toolkit.py`。截图和日志保留在本地，注明源码、包路径、缩放和测试环境。
- Niri 候选配置先准备对应的 include，再用目标版本的 `niri validate -c <配置路径>`。系统侧另跑 `sudo nixos-rebuild dry-run --flake .#warden`。构建和离屏样本都不能证明当前桌面已经切换。

## 部署与回退

1. 合入前检查主仓库、候选树和当前世代。Niri 主配置、Ghostty 主配置、Zellij 布局及部分模板直接引用主仓库，重载或重新取色就可能读到改动。若主线或世代已前进，先复核新增差异，再基于最新主线重建。
2. 获得应用授权后只从已审查的主仓库切换。新 Fish 用 `abbr --show | string match 'abbr -a -- hms *'` 只查看 `hms`，确认包含下方同一把部署锁后再执行。无匹配、缩写未加锁或使用非交互脚本时，改用下方命令。两种方式选一。占锁失败时等待前一任务完成，重新核对基线。不要删除锁文件或重复加锁。
3. 切换后核对世代、目标文件链接和相关进程。需要重启 DMS 时先确认桌面已解锁，再按[日常维护](./maintenance.md)操作。重启后检查插件、布局及日志。应用只重载受影响的部分。
4. 回退前从 `home-manager generations` 核实要恢复的路径和后来新增的改动。若切回旧代会丢失其他任务的成果，优先撤回对应提交后重新构建。直接执行旧代的 `activate` 也要用同一把锁。另核对主仓库直链、用户布局、插件和生成文件，避免覆盖后续编辑。

```bash
cd "$HOME/.dotfiles" || exit 1
git status --short
git rev-parse HEAD
home-manager generations | head -3
# 核对以上结果后执行
flock --nonblock --close "${XDG_RUNTIME_DIR:?}/warden-desktop-deploy.lock" \
  home-manager switch --flake .#dot@warden --no-write-lock-file
```

锁只协调使用它的部署命令。裸 `home-manager switch`、`nh home switch`、世代的 `activate` 和 `warden-build` 本身均不会获取这把锁。系统部署另行安排。
