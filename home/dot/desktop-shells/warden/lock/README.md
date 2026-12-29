# Warden 锁屏视觉

[lock.patch](./lock.patch) 适配 DMS 2 `9f39bde`。在 [dms-package.nix](../../dms-package.nix) 的 UI 层，紧接 `apply_ui_patch ${./warden/charge.patch}` 添加以下一行。补丁包含 `Modules/Lock/LockTones.js`，无需复制测试文件。

```nix
apply_ui_patch ${./warden/lock/lock.patch}
```

- 沿用 DMS 保存的位置、自动选位和壁纸。Warden 默认配色的 Expressive 时钟保留主色色相，区分透明表盘与浅色实底。仅在 DMS 已有的整屏亮度样本均较亮时，透明表盘与无底板状态行改用深色字。无样本或明暗混合时保留浅色字，透明表盘增加描边。局部高光下仍需检查可读性。
- 独立日期沿用启用状态和格式。默认配色下自然宽度最多占屏宽 30%，先缩字再省略。状态行按可见项分配媒体标题余量，保留背景、天气和媒体开关。通知标签给计数与溢出提示留位，不改变展示档位。
- 移除上述接线并重新构建 UI 可回退。补丁不写入设置，无需迁移用户布局。

## 离屏检查

在仓库根目录执行 `home/dot/desktop-shells/warden/lock/run.sh`。默认读取 PATH 中 DMS 对应的未接入本补丁的 UI，也可传入该版本 `share/quickshell/dms` 的绝对路径。需要本地 PySide6、Qt SVG、qmlcachegen 和 GNU patch。输出位于本目录的 `result-preview/`，重复执行会覆盖同名文件。

- `screens.png` 左列为内屏 1755×1097 @ 1.75，右列为外屏 2560×1440 @ 1。各行依次为晨、昼、暮、夜和白底。山湖静态图和示例色板来自 [Warden Live](../../../../../modules/system/desktop/warden-live/README.md)，仅供测试。
- `internal.json`、`external.json` 记录逻辑矩形、物理尺寸、合成通知可见标签和抽查的对比度。检查默认位置下的控件碰撞、长日期和媒体标题、窄通知、空列表、三档隐私、取样缺失、自选表盘色与 Warden 开关。用户手动重叠的布局保持原样。
- 先零模糊应用补丁并编译 QML 与 JS，再用 Qt 软件后端串行渲染。宿主复用 DMS 的选位函数和表盘字体，替换服务、基础控件及全文卡片。认证与电源区域仅用静态占位。未启动 Quickshell、登录主题或真实锁屏，不能据此判断实际认证、焦点、合成器缩放或热插拔行为。
