# 本机 Mihomo 控制面

Warden 使用 NixOS 管理本机 Mihomo 核心。桌面外壳不负责服务的启动、配置和授权。

## 安全边界

- Mihomo 服务以 root 运行，以便未来由配置显式启用 TUN；当前迁移不会自动开启 TUN、
  修改默认路由或替代路由器透明代理。`mihomo.service` 没有开机目标依赖，本机用户通过受限命令 `mihomo-lifecycle` 可以启动、停止或重启它。Polkit 仅授权本机用户 `dot` 对该唯一
  单元执行这三个动作；它不能管理其他 systemd 单元，也不能启用、禁用或屏蔽 Mihomo。
- 控制器固定为 `127.0.0.1:9090`，不监听局域网，也不设置远程管理入口。
- 配置和 provider 缓存位于 `/var/lib/mihomo`，由 impermanence 持久化，权限为 root-only。
- `mihomo-profile-import` 只接受**未定义** `external-controller` 或 `secret` 的配置，避免
  悄悄覆盖一个已经审计过的控制面。

## 从旧 FlClash 导入

旧 profile 保留在 `~/.local/share/com.follow.clash/` 直到下一次根目录清理；导入不会
删除它。先确认系统配置已切换，再执行：

```bash
sudo mihomo-profile-import \
  ~/.local/share/com.follow.clash/profiles/310018826903228416.yaml
```

该命令原子写入 `/var/lib/mihomo/config.yaml`，替换已有配置前会保存
`/var/lib/mihomo/backups/config.<UTC 时间>.yaml`，随后重启 `mihomo.service`。失败时，
若存在上一份配置则立即恢复它并尝试重启服务。

## 日常操作

```bash
systemctl status mihomo
journalctl -u mihomo -f
mihomo-lifecycle status
mihomo-lifecycle start
mihomo-lifecycle stop
mihomo-lifecycle restart
```

若导入配置已包含控制器或密钥，应先检查监听地址和权限，再单独评审。
