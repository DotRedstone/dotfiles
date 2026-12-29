# Warden 栏布局

[首次布局](../layout.json)使用同一条双屏顶栏。时钟单独居中，输入状态靠近焦点标题。左侧「更多」保留热力图、剪贴板、CPU 和内存。空间不足时，DMS 先缩短标题和媒体，再按冲突分区与优先级收纳媒体、手机互联或过宽的托盘。云盘、组网、通知、电池与控制中心保持直达，组件本身隐藏时不占位。此策略无法限制第三方组件的最大宽度。

控制中心保持八列。编辑、设置、锁定和电源位于首行，网络与专注开关沿用 Warden 圆角。音频设备紧随音量，磁盘与运行应用共享原快捷组。媒体位于末行，空闲时由 Warden 从三行收至一行。详情超过屏幕高度时沿用 DMS 的滚动容器。

## Dock

[DMS 构建定义](../../dms-package.nix)在 UI 层应用 [Dock 补丁](./dock.patch)。该补丁仅对显式设置 `wardenMatchPinnedApps: true` 且关闭 `separatePinnedAndRunningApps` 的 Dock 生效。预设不声明 `dockConfigs`，避免覆盖整组 Dock。

- `ApplicationStrip.qml` 在分离模式下始终单列固定项。合并后，开启 `groupByApp` 时同一 ID 的所有窗口共用固定项，关闭时仅第一个窗口占用固定位置。迁移保留原分组、跨屏过滤与溢出上限。
- 微信 desktop ID 为 `com.tencent.wechat`，窗口类为 `wechat`。Zen 的可见入口和窗口类为 `zen-beta`，`zen` 为隐藏兼容入口，Niri 规则接受两者。补丁只在另一端已固定且没有直接命中时借用其 ID。保留 DMS 全局替换的优先级，不修改固定列表、图标、窗口标题或通知匹配。两个别名均已固定时不删除任何一个。
- 交互验收需分别检查真实窗口 ID、固定项 ID、开窗、切换、多窗口选择与取消固定。桌面条目的 `StartupWMClass` 不能证明当前窗口实际报告的 ID。

## 单文件迁移

先确认拥有目标字段的活动文件。DMS 会按文件顺序覆盖顶层数组，脚本不跨文件合并。已有布局无需重新执行初始化。仅在没有其他写入者时操作。以下路径与 ID 为示例。

### 六列布局

显式传入 `--six`，可单选 `--bar ID` 或 `--center`。两项同时选择时，任一不匹配即取消整次迁移。此模式拒绝 `--dock`，不改固定项分离、停用栏、屏幕分配和隐私选项。脚本独立运行，首次预设与 Home Manager 激活不会调用它。

```bash
tool=home/dot/desktop-shells/warden/layout/migrate.py
file=work/shell/sample.json
python3 "$tool" "$file" --six --bar default --center
# 核对顺序与溢出策略，将预览输出的 PLAN 摘要赋给 plan
python3 "$tool" "$file" --six --bar default --center --apply "$plan"
python3 "$tool" "$file" --rollback "$plan"
```

- 顶栏要求匹配[原组件顺序](./migrate.py)、启用的全宽普通顶栏、药丸样式、标题尺寸 1 和默认溢出策略。只迁移顶栏时允许文件省略列数，已有列数必须为六。时钟单独居中，输入法与标题相邻，标题上限从 456 降至 288 逻辑像素。截图保持直达，CPU 和内存移至左侧「更多」。空间紧张时，DMS 在发生碰撞的区域收纳热力图、媒体、手机互联或托盘等组件。固定直达项和第三方组件的实际宽度仍需在两块屏幕上核对。
- 控制中心要求同一文件含六列声明与完整原排列。默认只接受无坐标的自动布局。停用、尺寸或分组变化均拒绝迁移。保留各卡片原尺寸，音频设备紧随音量，磁盘和运行应用留在同一快捷组。截图、锁定、编辑同排，媒体移到末行，播放状态变化时上方操作保持原位。
- DMS 2 `9f39bde` 的 `CcMetrics.gridStep` 为 0.5。`CcTileGrid.sizeWithHiddenTwin` 先按无限列宽读取亮度的 6.5，`clamped` 再经 `WidgetUtils.clampSize` 与 `GridLayout.dimension` 限制到六列。迁移保留 6.5，实际占满一行。

#### 已保存原版六列坐标

仅当控制中心已保存[原版坐标表](./migrate.py)中的全部位置时，在预览和应用时都增加 `--positioned`。必须同时选择 `--six --center`，可省略 `--bar default` 以单独处理控制中心。

```bash
python3 "$tool" "$file" --six --bar default --center --positioned
# 逐项核对 (row, col) 的变化，使用本次预览的 PLAN
python3 "$tool" "$file" --six --bar default --center --positioned --apply "$plan"
python3 "$tool" "$file" --rollback "$plan"
```

仅接受逐项相等的整数坐标。磁盘与运行应用必须没有 `row` 和 `col`，均归属同一快捷组，磁盘另有独立实例 ID。位置改变、缺项、类型不符或混合定位时整单拒绝。预览列出 11 项移动，保留前五行及各项实例 ID。

DMS 的 `GridLayout.packCells` 按从零开始的逻辑网格处理坐标，以半格为步长，冲突时向下移动再向上填补空隙。`DEditableGrid.committedItems` 把最终格位写回原条目，`CcTileGrid.withHidden` 合回组内成员。迁移同时更新排列与坐标，避免编辑器回写时重新排位。编辑模式下媒体仍占三行。

### 旧八列布局与 Dock

省略 `--six` 时按需选择 `--bar ID`、`--center`、`--dock ID`，各区域独立匹配。使用 Dock 选项前先确认运行中的 DMS 包含补丁。

```bash
tool=home/dot/desktop-shells/warden/layout/migrate.py
file=work/shell/sample.json
python3 "$tool" "$file" --bar default --center --dock dock
# 核对预览，将输出的 PLAN 摘要赋给 plan 后按需应用
python3 "$tool" "$file" --bar default --center --dock dock --apply "$plan"
# 如需回退
python3 "$tool" "$file" --rollback "$plan"
```

顶栏和控制中心分别要求原排列及可识别的布局参数，停用组件、手动定位、改组或自定义溢出策略会使对应区域跳过。Dock 仅处理指定的已启用分离栏，跳过停用应用条或冲突的实例选项。不会打开任何已关闭组件，也不读会话固定项。

### 两种布局的备份与回退

预览不写入文件。目标采用普通 JSON 格式，应用时重新缩进，仅改变预览中的布局语义。拒绝符号链接、硬链接、重复键和 `.disabled` 文件。

应用时独占创建同目录的 `.bak.<PLAN>` 备份，按 0600 权限原子替换目标。摘要绑定原文和迁移结果，任一变化均拒绝回退。回退逐字节恢复原内容，保留备份。同名备份会阻止再次应用，需另行安全保存。若 DMS 已回写，先比较差异并保留后续编辑。

## 合成回归

在含旧版提交 `9c11997` 的仓库根目录运行。使用本机 DMS 2 的布局函数，替代窗口、播放器、插件及传感器输入。`six.svg` 与 `six-positioned.svg` 分别对照[六列样本](./six.mjs)的自动布局和固定坐标迁移，`six-positioned.txt` 记录合成样本的坐标变化。`preview.svg` 对照旧八列和首次预设。示意图不能验证真实字体、弹窗点击、Wayland 缩放或运行中插件。

```bash
ui=$(dirname "$(dirname "$(realpath "$(command -v dms)")")")/share/quickshell/dms
node home/dot/desktop-shells/warden/layout/check.mjs "$ui"
rsvg-convert work/shell/six.svg -o work/shell/six.png
rsvg-convert work/shell/six-positioned.svg -o work/shell/six-positioned.png
rsvg-convert work/shell/preview.svg -o work/shell/preview.png
TMPDIR="$PWD/work/shell" python3 scripts/test-warden-md3.py
```

## Warden 曲名与控制中心翻页

在 `dms-package.nix` 的 `apply_ui_patch` 序列中，紧接 `layout/dock.patch` 依次接入 [media.patch](media.patch) 和 [page.patch](page.patch)。两个补丁相互独立，回退时可单独移除对应调用并重新构建。

- 曲名槽不足一个字号且放不下自然宽度时隐藏普通曲名，保留原宽度、控件、歌词和非 Warden 路径。字号是显示阈值，不能保证任意字体的字形都完整。
- 控制中心只在根项直接持有窗口焦点时处理无修饰键的 PageUp、PageDown。焦点在子控件、处于编辑或模态状态、无溢出或到达边界时放行。仅检查 FocusScope 的 activeFocus 无法区分子项获焦。

在本目录以 Python 3、PySide6、Qt Quick 和 GNU patch 执行离屏检查。输入为可信的 DMS QML 根目录。未接入时测试基线并在临时副本追加补丁，接入两项后加 `--integrated` 直接验证。

```bash
QT_SCALE_FACTOR=1 python3 -I check-interactions.py "$ui"
QT_SCALE_FACTOR=1.75 python3 -I check-interactions.py "$ui"
```

测试提取曲名可见性表达式和控制中心按键处理器，加载包内 DFlickable，使用模拟主题、滚动条和子控件。检查窄槽、短曲名、歌词切换、非 Warden、子项消费或放行按键及根项翻页。完整外壳下的歌词动画、嵌套列表与 Wayland 焦点需另行复验。

## 可选 Petal 桌面实例

[布局工具](petal.py)仅向标准输出生成候选，默认零实例，不读取或写入 DMS。依赖 Python 3，测试另需 PySide6。以下命令在本目录运行，示例 ID 和屏幕键均为合成值。

```bash
python3 petal.py
python3 petal.py --widget-type demoPetal --screen A 1755 1097 1.75 --screen B 2560 1440 1
python3 petal.py --wide --widget-type demoPetal --screen A 1755 1097 1.75 --screen B 2560 1440 1
python3 -B check-petal.py "$ui"
```

建议仅对需要的屏幕传入 `--screen`。参数依次为 DMS 显示键、逻辑宽高和缩放。选用 200×200 左上方版，`--wide` 优先尝试 400×190，宽版要求插件允许非正方形。尺寸不足时先退至方版，再跳过。算法按六列面板宽 456、右距 8、顶栏不高于 51、底部智能隐藏 Dock 唤出预算 120 估算。桌面层不占用工作区，窗口可覆盖组件。屏幕键或分辨率变化后需重新预览，静态片段不会动态重排。

仅在插件已启用、桌面零实例且没有同名位置时考虑接入。先核对插件注册 ID、最小尺寸及 SettingsData.getScreenDisplayName，插件名不能代替 ID。DMS 可根据实例自动启用插件。输出中的 settings 和 session 分别表示实例与逐屏位置，skipped 仅作诊断，不能将输出整体当作设置文件。使用 `change(instances, positions, candidate)` 在内存合并，保留原候选用于 `undo=True` 撤销。撤销仅删除未变化的候选实例及其位置，遇到后续编辑时拒绝操作。工具不管理插件启用状态，也不提供在线写入。
