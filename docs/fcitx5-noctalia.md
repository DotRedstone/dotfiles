# Fcitx5 与 DMS 主题同步

DMS 调用 Matugen 渲染 `warden_fcitx5`。为避免多份模板交错写入时反复重载，浅色和深色的圆角、Mellow、Inflex 主题合并为一份 `~/.cache/dms/fcitx5-themes.json`。
[同步脚本](../home/dot/fcitx5/sync-theme.py) 加锁后校验六套主题，逐文件原子替换 `~/.local/share/fcitx5/themes/` 下的 SVG 和配置。全部写完后只重载一次 Classic UI。输入不完整或校验失败时保留已有文件。模板目录沿用 Noctalia 的名称，运行时无需启动 Noctalia。

动态圆角主题使用独立项目 [fcitx5-theme-md3e](https://github.com/DotRedstone/fcitx5-theme-md3e)。[Flake](../flake.nix) 引用发行标签，锁文件固定提交和内容哈希。明暗两套共用七个源模板，由 [Home Manager 模块](../home/dot/fcitx5/theme.nix) 绑定到对应的颜色槽和主题名。Mellow 和 Inflex 沿用各自的三文件模板。

升级时先核对上游模板名称、颜色角色和图片引用，再修改标签并运行 `nix flake lock`。确认锁文件差异仅涉及该输入。构建后运行 `python3 -B scripts/check-desktop.py < result/home-files/.config/matugen/config.toml`，检查两种模式的渲染与引用。回退时一并恢复模块、同步脚本及锁定版本，重新生成主题。旧配置不会加载未引用的图标。

Classic UI 默认使用以下设置。

```ini
Theme=fcitx5-dynamic-rounded-light
DarkTheme=fcitx5-dynamic-rounded-dark
UseDarkTheme=True
```

Fcitx5 根据桌面明暗偏好选择主题。若两栏指向同一套文件，壁纸取色仍会更新，明暗切换却看不出差异。
Classic UI 5.1.25 重载时，已显示的 X11 候选框可能保留旧色，直到下一次输入。
同步脚本在重载后按 D-Bus 进程号、窗口类和名称定位可见候选框，发送 X11 `Expose` 请求重绘。
DMS 可能在 Matugen 钩子退出后才更新桌面门户。若候选框可见，脚本在后台等待目标明暗偏好，最多约 5 秒，匹配后重新确认窗口并补一次重绘。浅色接受门户的默认值和显式浅色值。
没有本地 X11 显示或候选框已关闭时跳过。原生 Wayland 窗口仍由 Fcitx5 自行刷新。
可用 `dms ipc call theme getMode` 查看桌面模式，再核对 `~/.config/fcitx5/conf/classicui.conf`。
手动修改后可单独重载 Classic UI，无需重启输入法。

```bash
busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 ReloadAddonConfig s classicui
```

## 首次取色前的回退

[圆角备用主题](../home/dot/fcitx5/rounded-fallback.nix)随用户软件包安装，使用本地三文件模板，首次取色前的边距和翻页按钮可能与动态主题不同。
用户目录中缺少主题文件时，Fcitx5 可从 `XDG_DATA_DIRS` 读取同名的备用文件。
Matugen 发布成功并重载 Classic UI 后，用户目录中的文件优先。验证时用临时 HOME 和独立会话，
分别检查缺少主题、生成动态主题、重载三个阶段，不删除现有主题。

## 兼容主题

默认使用动态圆角主题。Mellow 也适用于原生 Wayland 应用。
微信等 XWayland 应用出现黑角时，可选择 Inflex 的不透明矩形主题。
浅色使用 `noctalia-inflex-sync`，深色使用 `noctalia-inflex-dark-sync`。
