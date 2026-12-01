# 系统通知

桌面应用通过 `org.freedesktop.Notifications.Notify` 发送通知。默认由 DMS 2
显示；切换到 Clavis Shell 后，由当前外壳接管通知界面。外壳切换方式见
[桌面 Shell 说明](../home/dot/desktop-shells/README.md)。

## 链路流程

`应用程序 → D-Bus (org.freedesktop.Notifications) → 当前桌面外壳`

## 诊断与测试

先查看当前外壳与通知总线的所有者，再用合成内容测试显示：

```bash
desktop-shell status
busctl --user status org.freedesktop.Notifications
notify-send "测试通知" "这是一条合成通知"
```

`notify-send` 能显示只证明当前外壳的通知入口可用，不能证明 QQ 或微信已经
发出相应事件。检查真实应用时不要把通知正文或私人消息写入日志与聊天记录。

## 应用适配情况

- **Linux QQ**：原生调用 `Notify`，无需数据库桥接。
- **WeChat**：通过 `wechat-notify-bridge` 补充未发出的系统通知；实现与数据边界见[微信通知桥](./wechat-notify-bridge.md)。

## 故障排查

1. **合成通知不显示**：核对 `desktop-shell status`、当前外壳服务及
   `org.freedesktop.Notifications` 的总线所有者，再检查有无其他通知服务占用。
2. **仅 QQ 不显示**：先核对 QQ 是否发出原生 `Notify` 调用，再查桌面入口和
   portal；不要通过读取 QQ 消息数据库排障。
3. **仅 WeChat 不显示**：检查 `systemctl --user status wechat-notify-bridge`，
   按[微信通知桥](./wechat-notify-bridge.md)检查权限与持久化路径，不输出私有内容。

相关链接：

- [微信集成](./wechat.md)
- [桌面 Shell](../home/dot/desktop-shells/README.md)
