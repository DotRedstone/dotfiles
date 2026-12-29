# 快捷键面板检索

[Niri 主配置](../../../niri/config.kdl) 的 `Mod+Slash` 与 [DMS 默认绑定](../../dms-binds.kdl) 的
`Mod+Shift+Slash` 都调用 `dms ipc call keybinds toggle niri`。后者是初始值，实际绑定由 DMS 管理。
浮窗与覆盖层复用 `Modals/KeybindsContent.qml`。面板先过滤隐藏项和搜索词，再按分类、子分类、
标题、动作与触发方式等合并条目，同一组内按键帽序列去重。

[打包模块](../../dms-package.nix) 在 UI 层应用
`apply_ui_patch ${./warden/keys/search.patch}`。移除此行即可恢复原行为。
补丁仅在 Warden 下补充完整组合的键帽比较，如 `Mod+/` 与 `Mod+Slash`，可与中文关键词并用。
Print 键也可用 `PrintScreen` 或 `PrtScr` 检索。
相同键帽的不同键名可能同时命中。原有子串匹配、显示、快捷键捕获和执行方式保持不变。

## 离线检查

在仓库根目录使用 Qt 6.12 的 `qmltestrunner`、QtTest、offscreen 插件、GNU patch 和 dbus-run-session。
传入已应用 `surfaces.patch` 的 DMS 2 9f39bde UI 目录。若包含检索补丁，脚本先在临时副本中撤回它以建立对照。Nix 环境需让
`PATH`、`QML_IMPORT_PATH` 和 `QT_PLUGIN_PATH` 指向同版工具、QML 模块和插件。

```bash
ui="$(dirname "$(dirname "$(readlink -f "$(command -v dms)")")")/share/quickshell/dms"
bash home/dot/desktop-shells/warden/keys/check.sh "$ui"
```

脚本在临时 HOME、独立会话总线和离屏显示下串行运行，检查补丁前后两种屏幕尺寸、
中文和键帽检索、重复与隐藏项、窄窗长标题、空结果、上下滚动与 Esc 关闭请求。
预览写入 `work/rice3-keys/`。使用原面板逻辑和 KeyUtils，替换服务、主题及控件并移除
ShortcutInhibitor。预览仅用于比对合成结果，无法验证真实字体布局、合成器焦点归还或全局快捷键。
