# 桌面 Shell 模块与切换器

本目录打包并维护 **DMS 2 (`dux-shell`)** 与 **Clavis Shell (`StatIndet/quickshell`)**，并提供两者之间的实时切换。当前默认桌面外壳为 **DMS 2**。

| 范畴 | 位置 |
| --- | --- |
| 模块入口 | `default.nix` |
| DMS 2 (Dux Shell) 打包与默认服务 | `dms.nix` |
| [Warden MD3 布局与回退](../../../docs/dms.md#warden-md3-布局) | `warden/layout.json`、`warden/profile.py`、`warden/expressive.patch` |
| Warden UI 构建和公共组件样式 | [ui.nix](./warden/ui.nix)、[WardenStyle.qml](./warden/WardenStyle.qml)、[install-ui.py](./warden/install-ui.py) |
| DMS 通知和托盘补丁 | [dms-patch-notifications.py](./dms-patch-notifications.py) |
| DMS 深浅色向 Antigravity 的同步 | `dms-color-scheme.nix` |
| [DMS 主题](../../../docs/dms.md)与应用模板 | `dms-templates.nix`、`templates/` |
| Clavis Shell、`key-cli`、`qt6-m3shapes` 打包与按需服务 | `clavis.nix` |
| 快捷键模板及备份恢复 | `switch-binds.sh`、`dms-binds.kdl`、`clavis-binds.kdl` |
| 运行时外壳切换命令 (`desktop-shell`) | `switcher.nix` |

## 维护 Warden UI

`warden/ui.nix` 固定 Dux Shell 与 DCommon 的版本，依次应用通知补丁、布局补丁和公共组件样式。
`dms.nix` 复用同一版本的 Go 源码，单独编译后端，再把界面库接入启动脚本。
`WardenStyle.qml` 定义视觉规则，`WardenSettings.qml` 提供界面样式设置。
`install-ui.py` 连接主题属性、设置搜索和翻译，`plugin_controls.py` 调整插件表单、弹窗和标签。
构建时按上游的缩进约定比较补丁前后的根属性、信号和函数声明。匹配失败时先核对上游变动。

在仓库根目录运行以下命令可独立构建界面并验证两代插件入口。
离屏测试使用 PySide6 Essentials 6.10.2，在临时目录模拟 Quickshell 宿主、字体和插件存储。
测试编译原始构建产物，加载代表性控件，在三种窗口宽度下检查文字排版、键盘操作和保存次数。
选择项测试用替身提供下拉框信号，实际 Wayland 弹出层、输入法和多屏行为仍需在图形会话中检查。

```bash
ui=$(nix build --no-link --print-out-paths .#warden-ui)
python3 scripts/test-warden-ui.py "$ui"
python3 scripts/test-warden-md3.py
```

## 隔离与安全边界

- 登录会话通过 `Install.WantedBy` 默认启动 `dms.service`。`clavis-shell.service` 为按需服务，避免多个外壳同时抢占通知服务（`org.freedesktop.Notifications`）或顶栏区域。
- 切换命令 `desktop-shell` 会先停止其余外壳服务并由 systemd 回收对应服务的进程，随后启动目标外壳并同步系统托盘（`StatusNotifierItem`）。

切到 Clavis 时，将当前快捷键保存为 `binds.dms.kdl`，再写入
[`clavis-binds.kdl`](./clavis-binds.kdl)。重复切换不会将相同的模板备份为 DMS 配置。
DMS 启动时只在 `binds.kdl` 为空或与 Clavis 模板完全一致时恢复备份，其他内容保留。

## 切换与验证

构建与生效：

```bash
home-manager switch --flake path:.#dot@warden
```

运行时切换：

```bash
desktop-shell status    # 查看当前激活的外壳服务
desktop-shell dms       # 切换到 DMS 2 (Dux Shell)
desktop-shell clavis    # 切换到 Clavis Shell (StatIndet/quickshell)
```
