# Fcitx5 与 DMS 主题同步

[输入法模块](../home/dot/fcitx5/theme.nix)负责 Classic UI 选择、字体和静态回退主题。
[DMS 用户模板](../home/dot/desktop-shells/dms-templates.nix)为每种动态主题渲染
`theme.conf`、`panel.svg` 和 `highlight.svg`，输出位于可写的 `~/.local/share/fcitx5/themes/`。

| 主题 | 使用场景 |
| --- | --- |
| `fcitx5-dynamic-rounded-light`、`fcitx5-dynamic-rounded-dark` | 原生 Wayland 圆角候选框，保留现有主题 ID |
| `dms-mellow-sync`、`dms-mellow-dark-sync` | 原生 Wayland 圆角主题 |
| `dms-inflex-sync`、`dms-inflex-dark-sync` | 微信 UOS 等 XWayland 应用，使用不透明矩形避免黑角 |

Home Manager 更新已知的旧主题名，保留其他个人选择。静态 Mellow、Inflex 主题不带
`-sync`，可在动态模板尚未生成时使用。不要把主题目录整体改成只读链接。

配色更新后通过 D-Bus 请求 Classic UI 重载，避免重启整个输入法进程。
如需手动验证，运行以下命令。

```bash
busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadAddonConfig s classicui
```

相关说明见 [DMS 主题](./dms.md)和 [Fcitx5 与 Rime](./fcitx5-rime.md)。
