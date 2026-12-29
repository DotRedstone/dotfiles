# 控制中心形状与动效

以下补丁应用在 [shell.patch](../shell.patch) 之后。接入点为 [dms-package.nix](../../dms-package.nix) 的 `apply_ui_patch`，单独回退时移除对应调用并重新构建。

- [tile.patch](./tile.patch) 让 Warden 普通大按钮的未选中轮廓沿用 `CcMetrics.pillRadius`。直接取半高会绕过固定圆角、圆角强度和经典样式，同一行的蓝牙、勿扰和夜间模式可能与音频设备、快捷组成员轮廓不一致。选中态仍使用 `warden.corner(18)`，固定为零和强度为零时允许直角。无背景快捷组仅靠前景与交互层反馈状态。
- [motion.patch](./motion.patch) 让控制中心网格使用 `CcMetrics.animationsEnabled`。公共网格只判断动画速度，单独启用减少动效时仍会在空闲和播放之间插值槽位高度。补丁保留其他网格和正常动效。

- [focus.patch](./focus.patch) 仅在 Warden 大按钮已选中且内部开关获焦时检查环色。优先保留对比度达到 3∶1 的用户焦点色，否则由 DMS 的 `Contrast.readableOn` 从卡片前景及明暗令牌中选择。保留整卡焦点环、线宽、偏移和关闭选项。

## 离屏验证

在本目录运行，需要 Python 3、GNU patch 和 Qt 6 的 `qmltestrunner`。可用 `QMLTESTRUNNER` 指定其绝对路径。输入目录应为可信的 Warden QML 包。

```bash
ui=$(dirname "$(dirname "$(readlink -f "$(command -v dms)")")")/share/quickshell/dms
python3 check.py "$ui" --baseline --output .preview/base
python3 check.py "$ui" --focus-only --output .preview/fixed
QT_SCALE_FACTOR=1.5 python3 check.py "$ui" --focus-only --output .preview/scale15
```

`--baseline` 直接测试输入副本，用于复现或验收已集成版本。示例的 `--focus-only` 适用于已含圆角与动效补丁的包，只追加焦点补丁。省略两种参数时在临时副本上依次零模糊应用全部三份补丁。

焦点回归检查 Tab、空格操作后内部开关的实际焦点，采样焦点环和卡片底色，并验证自选环色和零线宽。对比 `six-focus.png`、`eight-focus.png` 和 `bluetooth-focus.png`，关闭 Warden 后的 `warden-off.png` 应保持一致。

测试加载包内的网格、槽位、按钮、快捷组、状态层、焦点环、形状函数及 Warden 令牌。六列和八列预览分别覆盖空闲展开、播放按压、隐藏组背景，另有固定圆角及强度对照。检查尺寸归零恢复、开关、Tab 与激活、音频输入输出、编辑时高卡片展开和减少动效。

宿主隔离 HOME 与运行目录，使用合成布局、服务和色板，不启动 DMS。字母代替图标，详情内容、媒体卡片和编辑器外框为占位。真实设备、Wayland 弹窗焦点、字体和 GPU 波纹需在集成后另行验证。
