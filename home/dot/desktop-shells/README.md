# 桌面 Shell 模块与切换器

本目录打包并维护 **DMS 2 (`dux-shell`)** 与 **Clavis Shell (`StatIndet/quickshell`)**，并提供两者之间的实时切换。当前默认桌面外壳为 **DMS 2**。

| 范畴 | 位置 |
| --- | --- |
| 模块入口 | `default.nix` |
| DMS 2 (Dux Shell) 打包与默认服务 | `dms.nix` |
| DMS 通知和托盘补丁 | [dms-patch-notifications.py](./dms-patch-notifications.py) |
| DMS 深浅色向 Antigravity、VS Code 系编辑器的同步 | `dms-color-scheme.nix` |
| Clavis Shell、`key-cli`、`qt6-m3shapes` 打包与按需服务 | `clavis.nix` |
| 快捷键模板及备份恢复 | `switch-binds.sh`、`dms-binds.kdl`、`clavis-binds.kdl` |
| 运行时外壳切换命令 (`desktop-shell`) | `switcher.nix` |

升级 Dux Shell 时先复制目标版本的 `quickshell/` 到临时目录，再把副本路径传给
`python3 dms-patch-notifications.py`。脚本会原地改写文件，找不到替换目标时立即失败。
构建阶段在安装目录执行相同补丁。

## 隔离与安全边界

- 登录会话通过 `Install.WantedBy` 默认启动 `dms.service`。`clavis-shell.service` 为按需服务，避免多个外壳同时抢占通知服务（`org.freedesktop.Notifications`）或顶栏区域。
- `noctalia.service` 已退出切换器管理范围，仅作为独立按需服务保留；其视觉系统（颜色令牌与用户模板）仍被各应用主题引用。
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
