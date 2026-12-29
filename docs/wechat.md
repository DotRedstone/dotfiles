# 微信集成 (WeChat)

WeChat UOS 在 Niri 下使用 XWayland，输入法候选框可能出现显示问题，且系统通知
不稳定。本仓库分别提供主题兼容方案与通知桥服务；桌面外壳的当前入口见
[桌面 Shell 说明](../home/dot/desktop-shells/README.md)。

## 窗口配色

[微信主题模块](../home/dot/wechat/theme.nix)仅匹配 `wechat` 窗口。色板同步、验证和回退见
[Niri 窗口底色](desktop-niri.md#窗口底色)。客户端升级后需复核底色和文字对比度。

## 输入法适配 (IME)

微信通过 XWayland 和 Qt 的 Fcitx 输入模块创建 D-Bus 输入上下文。XWayland 重建后，已运行的 Fcitx5 可能失去 X11 连接，微信候选框可能退回默认配色。[微信启动器](../home/dot/wechat/package.nix)在客户端启动前调用 `fcitx5-remote --check -x` 补接当前显示器，已连接或输入法未运行时继续启动微信。

白底蓝色或明暗不匹配时，先检查[桌面明暗和 Classic UI](fcitx5-noctalia.md)。用 `busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 DebugInfo` 核对 `program:wechat frontend:dbus` 是否在对应的 X11 组内。补接不会迁移已建立的输入上下文。若旧上下文仍未分组，完成当前输入后重新启动微信或 Fcitx5。

透明圆角出现黑角时使用不透明的 Inflex 兼容主题。保留全局透明度和毛玻璃设置。

## 通知桥接

`wechat-notify-bridge.service` 是用户级服务，用于补充微信未发出的系统通知。
其数据来源、SQLCipher 密钥处理、安全边界和故障检查统一记录在
[微信通知桥](./wechat-notify-bridge.md)。查看服务状态：

```bash
systemctl --user status wechat-notify-bridge
```

相关链接：
- [系统通知](./notifications.md)
- [输入法配置](./fcitx5-rime.md)
