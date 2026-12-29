# 启动器应用列表

[应用结果补丁](./app-results.patch)以 [DMS 包](../../dms-package.nix) 的最终 UI 为基线，在现有 [启动器补丁](../launcher.patch) 和 [外观补丁](../shell.patch) 后应用。仅 Warden 的应用列表启用以下行为。

- 搜索高亮由转义文本和 `<b>` 组成，标题与副标题使用 `Text.StyledText` 按实际字形单行省略。升级时若控制器生成其他标签，需复查支持范围。
- 手动滚动退出键盘导航。再次使用方向键或翻页键时，沿用列表的可见区计算，即使首末项的索引没有改变也重新定位。悬停不改变回车目标。

单独回退时从打包步骤移除本补丁，保留原有启动器补丁。已部署时可恢复上一个 Home Manager 世代。

## 离屏回归

使用尚未合入本补丁的 DMS 2 `9f39bde` 最终 UI 目录。在仓库根目录执行以下命令。需要带 Qt Quick、Qt Test 的 PySide6、匹配的 Qt 离屏插件与 QML 模块、GNU patch 和 dbus-run-session。Nix 分包环境可通过 `QT_PLUGIN_PATH` 和 `QML_IMPORT_PATH` 指向与 PySide6 链接版本一致的目录。

```bash
ui=$(dirname "$(dirname "$(readlink -f "$(command -v dms)")")")/share/quickshell/dms
bash home/dot/desktop-shells/warden/launcher/check.sh "$ui" work/rice3-launcher/previews
```

脚本分别验证 2560×1440（1×）和 1755×1097（1.75×）两个逻辑屏幕。每档依次运行基线、候选和候选关闭 Warden 三组。基线和关闭组应复现长标题越界、首末项滚出后同向按键未恢复可见的问题。候选组应同时消除两项问题。输出的 `before-*` 与 `after-*` PNG 覆盖预编辑、长文本、悬停、首末项和空结果。

测试在临时 HOME、私有会话总线和 Qt 软件渲染下加载实际 Spotlight、搜索框、结果行、列表与导航函数。用合成应用替代数据源，用普通数组替代 Quickshell ScriptModel，分组标题及外围面板使用替身。回车和 Esc 只记录调用。合成输入法事件覆盖预编辑、取消和提交。真实输入法候选窗、Wayland 焦点交接、动态数据刷新与应用执行仍需独立验证。

## 跨屏浮窗

[floating-show.patch](floating-show.patch) 合并等待显示的请求，保留最后的查询。关闭时取消待显示请求，移屏前释放旧屏登记。移除此补丁的打包调用并重建即可撤回。
Warden 的 Spotlight 在启用减弱动效或模态动画时长为零时，跳过平移与淡入淡出。

在仓库根目录运行 `python3 -IB home/dot/desktop-shells/warden/launcher/test-floating.py "$ui"`，传入已应用补丁的 UI 目录。测试使用无头 Sway 和 wtype，覆盖完整和聚焦布局下的快速开关、查询替换及键盘焦点归还。
