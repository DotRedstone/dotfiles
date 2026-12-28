# Fcitx5 与 DMS 主题同步

DMS 调用 Matugen 渲染[用户模板](../home/dot/desktop-shells/user-templates.toml)，
同时生成浅色和深色两套文件到 `~/.local/share/fcitx5/themes/`。模板路径沿用 Noctalia 的目录名，
运行时无需启动 Noctalia。

[Home Manager 模块](../home/dot/fcitx5/theme.nix) 为 Classic UI 配置以下默认值。

```ini
Theme=fcitx5-dynamic-rounded-light
DarkTheme=fcitx5-dynamic-rounded-dark
UseDarkTheme=True
```

Fcitx5 根据桌面明暗偏好选择主题。若两栏指向同一套文件，壁纸取色仍会更新，明暗切换却看不出差异。
可用 `dms ipc call theme getMode` 查看桌面模式，再核对 `~/.config/fcitx5/conf/classicui.conf`。
手动修改后可单独重载 Classic UI，无需重启输入法。

```bash
busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadAddonConfig s classicui
```

## 首次取色前的回退

[圆角备用主题](../home/dot/fcitx5/rounded-fallback.nix)随用户软件包安装，复用动态模板的形状与边距。
用户目录中缺少主题文件时，Fcitx5 可从 `XDG_DATA_DIRS` 读取同名的备用文件。
Matugen 发布成功并重载 Classic UI 后，用户目录中的文件优先。验证时用临时 HOME 和独立会话，
分别检查缺少主题、生成动态主题、重载三个阶段，不删除现有主题。

## 兼容主题

默认使用动态圆角主题。Mellow 也适用于原生 Wayland 应用。
微信等 XWayland 应用出现黑角时，可选择 Inflex 的不透明矩形主题。
浅色使用 `noctalia-inflex-sync`，深色使用 `noctalia-inflex-dark-sync`。
