# 服务器收编清单

这里记录所有已知云主机。它与 `hosts/` 的职责不同：`hosts/` 只接受已经审计、可由
Flake 重建的配置；本目录保存在线状态、缺失信息和收编条件，防止未验证的声明配置
覆盖正在运行的服务。

## 收编规则

一台机器只有同时满足以下条件，才能从本目录移入 `hosts/<name>/` 并加入
`nixosConfigurations`：

1. 已确认架构、启动方式、磁盘设备、分区和网络接口；
2. 已盘点服务、可变数据路径、监听端口与依赖；
3. 已将恢复所需密钥以 SOPS 密文保存，并在独立位置验证恢复；
4. 已在保留 SSH 会话的前提下完成 `nixos-rebuild test`；
5. 配置通过 `nix flake check path:/home/dot/.dotfiles/servers`。

## 当前状态

| 主机 | 当前状态 | 下一步 |
| --- | --- | --- |
| `conduit` | 已受管 | 日常维护与备份策略 |
| `hopper` | 已受管 | 日常备份策略与恢复演练 |
| `repeater`（阿里云中转及应用服务节点） | 已纳入 Flake（2026-11-23 并入 `hosts/repeater/`）；远程激活待核对 | 远程 `nixos-rebuild test` / `switch` 验证、AstrBot 统一通知接入与旧环境清理 |
| `target` | 已退役（2026-11-10） | 见 [target 收编卡](./target.md)；已从 Flake 移除 |
| `beacon` | 根目录 `hosts/beacon` 已有 macOS / nix-darwin 声明，不属于本服务器 Flake | 已启用 nix-darwin，见 [Beacon 状态卡](./beacon.md) |

`repeater` 不登记登录凭据，仅有 Hopper 备份拉取所用的 restic/SSH 凭据；
详见 [repeater 收编卡](./repeater.md) 中的备份与服务级过渡记录。

各主机的已知事实、历史状态和安全边界见同目录的单独文件；以当前 Flake 输出
判定构建入口，以实际 generation 和服务验收判定现网状态。
