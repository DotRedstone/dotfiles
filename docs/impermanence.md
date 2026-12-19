# 持久化存储 (Impermanence)

本系统采用 Btrfs 子卷配合 [Impermanence](https://github.com/nix-community/impermanence) 实现了“无状态根目录 (Stateless Root)”设计。

## Btrfs 子卷布局

| 子卷路径 | 挂载点 | 职责 |
| :--- | :--- | :--- |
| `@` | `/` | 根目录。每次启动时回滚至干净状态。 |
| `@home` | `/home` | 用户家目录。 |
| `@nix` | `/nix` | Nix Store。 |
| `@persist` | `/persist` | **持久化层**。存放必须保留的数据。 |
| `@log` | `/var/log` | 日志存储。作为独立子卷，**禁止**在 Impermanence 中再次持久化。 |
| `@swap` | `/swap` | 交换文件目录。 |
| - | `~/.local/share/keyrings` | **GNOME Keyring** 存储（由 `user-secrets.nix` 持久化） |

## 持久化原则

- **`/persist` 必须可写**: 所有的持久化路径都会链接至此，确保其分区未被挂载为只读。
- **系统身份敏感信息禁令**:
  - **严禁**持久化 `/etc/shadow`, `/etc/passwd`, `/etc/group`, `/etc/gshadow`。
  - 密码哈希统一存放在 `/persist/secrets/*.passwd` 并在 `modules/system/users/accounts.nix` 中引用。
- **neededForBoot**: 关键挂载点（如 `/persist`）在 `mounts.nix` 中必须标记为 `neededForBoot = true`。

## 启动回滚与恢复

`warden-rollback` 使用根挂载声明的设备，以 `subvolid=5` 挂载顶层。先检查
`@`、`@blank` 并在 `old_roots/` 创建候选快照，用 GNU mv 的
`--exchange --no-copy` 原子交换两个子卷。交换失败时原根仍在 `@`。自动清理只处理时间戳命名的子卷，保留最近 15 份。

调整回滚逻辑后先运行 `sudo nixos-rebuild dry-run --flake .#warden`。首次重启前
核对根设备的 PARTUUID、顶层子卷与可用空间，保留上一代引导项和救援介质。
若检查发现 `@` 缺失，应先从救援环境核对顶层和
`old_roots/`，从确认完好的旧根创建可写的 `@` 快照后再启动。切换引导项
不会自动恢复缺失的子卷。同盘快照不能应对磁盘损坏，重要数据另做异地备份。

运行 `nix shell --inputs-from . nixpkgs#coreutils -c ./scripts/test-warden.sh`
可在临时目录中模拟切换与故障。测试使用真实的目录交换，但不挂载 Btrfs。
实机重启后运行 `./scripts/check-persistence-health.sh`，再用
`journalctl -b -u warden-rollback.service` 核对本次 initrd 日志。

## 换盘恢复顺序

1. 在独立介质上核对可用的备份和解密材料。优先覆盖 `@persist`、`@home` 中
   未被持久化规则接管的文件，以及独立保存的 age 身份。先在临时目录试恢复一份
   普通文件，并确认可以使用备份的身份解密；不要将密钥和解密内容写入日志。
2. 从救援环境用 `lsblk -o NAME,FSTYPE,UUID,PARTUUID,MOUNTPOINTS` 核对新旧设备。
   按上表准备子卷，保留干净的 `@blank`，从它创建可写的 `@`。在恢复前按
   [挂载声明](../hosts/warden/mounts.nix)核对各目标，尤其是 `/persist` 和 EFI。
3. 保留权限、属主和扩展属性，分别恢复用户文件与持久化数据。先核对两个
   `/persist/secrets/*.passwd` 文件、SSH 身份和 age 身份，再安装系统。
   新盘需要同时更新根设备、EFI 以及 [休眠配置](../hosts/warden/default.nix)；
   重新创建交换文件后用 `btrfs inspect-internal map-swapfile -r` 读取新偏移。
4. 从已验证的仓库修订构建系统。首次登录后检查真实挂载、回滚日志、密码登录和
   SOPS 服务，再恢复 Home Manager。验证项目、文档与应用数据可读，完成第二次
   重启与快照检查后再处理旧盘。

## 维护与风险

`persist-snapshot.timer` 每日为 `@persist` 创建只读快照。快照保存在同一设备的
Btrfs 顶层 `persist_snapshots/` 目录。清理时保留最近 10 份和最近 7 天内的所有快照。

> [!CAUTION]
> 修改 `modules/system/persistence/` 之前务必执行 `nixos-rebuild dry-run`。
> 错误的持久化配置可能导致系统在引导阶段因为挂载失败而进入应急模式 (Emergency Mode)。

- **恢复快照**: 在回滚 `@persist` 子卷前，请确保已备份最新的密钥。
- **挂载点检查**: 修改持久化目录后，检查 `ls -la` 确认软链接指向正确。

相关链接：
- [架构概览](./architecture.md)
- [密钥管理](./secrets-sops.md)
