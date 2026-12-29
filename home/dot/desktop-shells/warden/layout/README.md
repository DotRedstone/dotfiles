# Warden 栏布局

[首次布局](../layout.json)使用同一条双屏顶栏。时钟单独居中，输入状态靠近焦点标题。左侧「更多」保留热力图、剪贴板、CPU 和内存。空间不足时，DMS 先缩短标题和媒体，再按冲突分区与优先级收纳媒体、手机互联或过宽的托盘。云盘、组网、通知、电池与控制中心保持直达，组件本身隐藏时不占位。此策略无法限制第三方组件的最大宽度。

控制中心保持八列。编辑、设置、锁定和电源位于首行，网络与专注开关沿用 Warden 圆角。音频设备紧随音量，磁盘与运行应用共享原快捷组。媒体位于末行，空闲时由 Warden 从三行收至一行。详情超过屏幕高度时沿用 DMS 的滚动容器。

## Dock

在 `dms-package.nix` 的 UI 补丁序列中，`charge.patch` 后可追加 `apply_ui_patch ${./warden/layout/dock.patch}`。该补丁仅对显式设置 `wardenMatchPinnedApps: true` 且关闭 `separatePinnedAndRunningApps` 的 Dock 生效。预设不声明 `dockConfigs`，避免覆盖整组 Dock。

- `ApplicationStrip.qml` 在分离模式下始终单列固定项。合并后，开启 `groupByApp` 时同一 ID 的所有窗口共用固定项，关闭时仅第一个窗口占用固定位置。迁移保留原分组、跨屏过滤与溢出上限。
- 微信 desktop ID 为 `com.tencent.wechat`，窗口类为 `wechat`。Zen 的可见入口和窗口类为 `zen-beta`，`zen` 为隐藏兼容入口，Niri 规则接受两者。补丁只在另一端已固定且没有直接命中时借用其 ID。保留 DMS 全局替换的优先级，不修改固定列表、图标、窗口标题或通知匹配。两个别名均已固定时不删除任何一个。
- 交互验收需分别检查真实窗口 ID、固定项 ID、开窗、切换、多窗口选择与取消固定。桌面条目的 `StartupWMClass` 不能证明当前窗口实际报告的 ID。

## 单文件迁移

先确认拥有目标字段的活动文件。DMS 会按文件顺序覆盖顶层数组，脚本不跨文件合并。已有布局无需重新执行初始化。仅在没有其他写入者时操作，按需选择 `--bar ID`、`--center`、`--dock ID`。以下路径与 ID 为示例，Dock 选项需先接入补丁。

```bash
tool=home/dot/desktop-shells/warden/layout/migrate.py
file=work/shell/sample.json
python3 "$tool" "$file" --bar default --center --dock dock
# 核对预览，将输出的 PLAN 摘要赋给 plan 后按需应用
python3 "$tool" "$file" --bar default --center --dock dock --apply "$plan"
# 如需回退
python3 "$tool" "$file" --rollback "$plan"
```

预览不写入。顶栏和控制中心分别要求原排列及可识别的布局参数，停用组件、手动定位、改组或自定义溢出策略会使对应区域跳过。Dock 仅处理指定的已启用分离栏，跳过停用应用条或冲突的实例选项。不会打开任何已关闭组件，也不读会话固定项。目标采用普通 JSON 格式，应用时重新缩进，仅改变预览中的布局语义。拒绝符号链接、硬链接、重复键和 `.disabled` 文件。

应用时独占创建同目录的 `.bak.<PLAN>` 备份，按 0600 权限原子替换目标。摘要绑定原文和迁移结果，任一变化均拒绝回退。回退逐字节恢复原内容，保留备份。同名备份会阻止再次应用，需另行安全保存。若 DMS 已回写，先比较差异并保留后续编辑。

## 合成回归

在含旧版提交 `9c11997` 的仓库根目录运行。使用本机 DMS 2 的布局函数，替代窗口、播放器、插件及传感器输入。输出为示意图，不能验证真实字体、弹窗点击、Wayland 缩放或运行中插件。

```bash
ui=$(dirname "$(dirname "$(realpath "$(command -v dms)")")")/share/quickshell/dms
node home/dot/desktop-shells/warden/layout/check.mjs "$ui"
rsvg-convert work/shell/preview.svg -o work/shell/preview.png
TMPDIR="$PWD/work/shell" python3 scripts/test-warden-md3.py
```
