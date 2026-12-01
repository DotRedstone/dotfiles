# target 收编卡（已退役）

2026-11-10 已将 `target`（腾讯云，`81.69.253.208`）从 `servers/flake.nix`、
私有 overlay 及 `repeater-nixos` 中移除，正式退役。本页保留 2026-10-13 的
收编与运行快照作为历史记录；双节点代理改用 Conduit/Hopper 交叉探测，见
[部署侧交接](../proxy-deployment/README.md#回源证明与可信探测)。

## 2026-10-13 已确认的历史状态

- 主机名为 `target`，2026-10-13 运行 `26.11.20260831.34ab990`，
  `system.stateVersion` 为 `26.05`；SSH 可用，`dot` 可无密码 sudo。
- 当时没有 failed systemd unit。
- `hosts/target/` 当时属于 `servers/flake.nix`，包含硬件、SSH、防火墙、EasyTier 和游戏 TCP/UDP 端口转发；没有 HTTP 反代或代理服务。
- 当时已接入独立 Restic SFTP 仓库：每日将 EasyTier 持久状态备份到 Hopper，之后镜像至 R2，
  并每月进行异地抽样完整性校验。

## 优选探测入口的历史核对

2026-10-13 的只读核对确认，配置的公网 SSH 地址可连至 `target`，Nginx 运行中，
但没有 `80/443` 监听或 TLS 虚拟主机；当时主机防火墙规则也未放行这两个端口。
Conduit 与 Hopper 从各自公网连接该地址的 `80/443` 均超时。工作站网络受 TUN
影响，其本地 TCP 连接结果不用于判定公网可达性。上述证据不能区分腾讯云安全组
是否同时阻断了端口；当时也没有可用的腾讯云只读 CLI 凭据。由于 Target 不再
承担探测入口，安全组 443 不再是 v2 灰度的待办项。

当日主机无 ACME 单元或证书目录，SOPS 曾为未启用预览登记独立 DNS-01 token
和探测环境；尚未部署证书与服务。历史准备和凭据后续处理见
[代理部署数据](../proxy-deployment/README.md#target-历史探测预览已废弃)。
Cloudflare 上拟用于隔离探测的 `host-3.example.test` 当时尚无 DNS 记录。
锁定 Worker 源码曾在 Flake 中预接入 Target 的默认关闭模块；该模块现已从仓库移除。
`codex/target-probe-dryrun` 保留为未合并、未部署的历史预览。
关闭状态的求值未生成探测服务，也未改变防火墙或 Nginx。源码求值与 SSH 核对
不证明公网 HTTPS 探测可用。

## 历史退役前核对项

- 硬件、磁盘、启动方式和云平台网络；
- 正在运行的服务、端口、服务数据和外部依赖；
- 是否属于国内 EasyTier 网络、游戏转发入口是否仍在使用；
- 需要进入 SOPS 的密钥，以及恢复测试所需的最小数据集。

## 历史维护约束

当时维护现有服务须核对持久数据和备份恢复状态，不把反代运行时缓存误当成
需要备份的数据。Target 已从当前 Flake 移除；若恢复实例，应重新盘点并按
[服务器收编规则](./README.md#收编规则)接入。
