# Warden 的 DMS 主题

桌面统一使用 DMS 2。取色、应用集成和插件验证见[桌面模块](../home/dot/desktop-shells/README.md)。

## Warden MD3 布局

[布局预设](../home/dot/desktop-shells/warden/layout.json)仅在首次启动且没有已有设置、活动片段或停用片段时自动安装。
顶栏中间包括时钟和插件，控制中心保留网络、蓝牙、勿扰、夜灯与媒体卡片。预设不覆盖壁纸、明暗偏好或固定种子，允许媒体封面取色。

DMS 按文件名顺序合并配置片段。同名的顶层选项可能覆盖整个数组。调整前备份 `~/.config/dms/settings.json` 和 `~/.config/dms/config.d/`。

### 社区插件和公共组件

Warden UI 在 DMS 原有导入路径中提供统一样式。新版插件通过 `qs.DCommon.Widgets` 使用，
旧版 `qs.Widgets` 的 `Dank*` 组件继承同一实现。插件设置项也沿用这套控件。
桌面和插件通过 `Theme` 与 `Style` 共享壁纸色板、文字与图标字重、圆角、选中态和按压反馈。
插件自行绘制的图形、硬编码颜色和显式覆盖的属性由插件维护。

打开 DMS 的 **设置 → 界面样式 → Warden UI**，
也可以在设置里搜索 `Warden`、`浮岛` 或 `莫奈`。调整后直接观察当前窗口、顶栏和插件的变化。

| 选项 | 作用 |
| --- | --- |
| 统一桌面和插件样式 | 关闭后保留顶栏和控制中心布局。手动设置时对应 `wardenUiEnabled` |
| 选中项配色 | 标签、菜单、滑块跟随壁纸色板中的主色、辅色或第三色，同时切换对应的前景色 |
| 加粗标签和图标 | 切换控件的默认字重，保留用户字体与插件显式指定的字重 |
| 顶栏浮岛不透明度 | 仅在有 Warden 浮岛时显示，范围为 60% 到 100%，本机布局预设为 100% |

插件的长标题会为右侧操作留出空间，窄窗口的选择项会将标签放到下拉框上方。
键盘可用空格切换开关、方向键微调滑块，输入文本后按回车或移出焦点保存。
构建方式和验证范围见[桌面模块](../home/dot/desktop-shells/README.md#验证)。

## 布局切换与恢复

`warden-md3 status` 查看布局状态。`off` 将现有片段重命名为 `.json.disabled`，`on` 恢复该文件。
没有片段时，显式运行 `warden-md3 init` 可从已有设置和布局预设生成新片段，保留第一条普通顶栏的屏幕分配与插件。更新布局时避免设置面板同时回写，变更在 DMS 重新加载后生效。

## 配色兼容

Matugen 用户模板保留原有应用输出路径。部分路径中仍有 `noctalia`，无需运行旧外壳。
仅当曾使用上游 DMS 专用文件名且确实需要迁回时，才在备份后手动运行 `python3 home/dot/desktop-shells/migrate-themes.py`。
脚本调整 GTK 导入、Fcitx5、btop 与 Yazi 的已知选择器。Home Manager 不自动执行此操作。

## 回归测试

在仓库根目录执行以下命令，用户配置测试使用临时目录。

```bash
python3 scripts/test-dms-migration.py
python3 scripts/test-warden-md3.py
bash scripts/test-warden.sh
ui=$(nix build --no-write-lock-file --no-link --print-out-paths .#warden-ui)
QT_SCALE_FACTOR=1 python3 scripts/test-warden-ui.py "$ui"
QT_SCALE_FACTOR=1.5 python3 scripts/test-warden-ui.py "$ui"
```

CI 的独立 Matugen 检查使用合成色模拟 DMS 的终端色板。五项社区模板、真实壁纸取色、跨屏弹窗和输入法仍需图形会话验证。
