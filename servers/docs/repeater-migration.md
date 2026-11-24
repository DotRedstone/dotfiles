# Repeater 迁移与恢复说明

`repeater` 是运行 NixOS 26.05 的阿里云 ECS（`x86_64-linux`、`47.110.239.66`），由 `servers/hosts/repeater/` 声明式管理。

## 磁盘与启动

- 引导方式：UEFI + `systemd-boot`（`boot.loader.efi.canTouchEfiVariables = false`）
- 磁盘布局（`hosts/repeater/disko.nix`）：`/dev/vda`
  - `/dev/vda1`：1G `vfat`，挂载 `/boot`
  - `/dev/vda2`：39G `ext4`，挂载 `/`
- 平台：`profiles/qemu-guest.nix`，串口参数 `console=tty0 console=ttyS0,115200n8`

## 声明式服务与数据目录

| 服务 | 监听/端口 | 状态与数据目录 | 说明 |
| --- | --- | --- | --- |
| `easytier-repeater` | `11010/tcp,udp`、`10.8.0.2/24` | `/var/lib/easytier` | 固定 EasyTier 2.4.5；已移除退役节点 `81.69.253.208:11010` |
| `nginx` | `80,443,8443,25565/tcp`、`24454/udp` | `/var/lib/acme` | ACME DNS-01 (Cloudflare)，stream 转发至 `10.0.0.187` |
| `komari-server` | `127.0.0.1:25774` | `/var/lib/komari/data/komari.db` | 每日 03:20 UTC 备份至 `/var/backup/komari`（保留 30 天） |
| `komari-agent` | — | — | 上报本机指标至 `127.0.0.1:25774` |
| `coding2api` | `127.0.0.1:7866` | `/var/lib/coding2api` | 首次启动生成 `app_secret.env` |
| `user@995` (`astrbot`) | `127.0.0.1:6185`（反代） | `/var/lib/astrbot` | 用户级 systemd linger 服务；系统层保留 `uid/gid 995` |

## 密钥与 SOPS

- 密钥文件：`servers/secrets/repeater.yaml`（由工作站恢复公钥与 `repeater` SSH host key 派生的 age 公钥共同加密）。
- 包含键：`acme/CF_DNS_API_TOKEN`、`easytier/ET_NETWORK_SECRET`、`easytier/ET_MULTI_THREAD`、`easytier/ET_BIND_DEVICE`、`komari/KOMARI_TOKEN`。
- 重建机器时需保留 `/etc/ssh/ssh_host_ed25519_key`，否则无法解密 `secrets/repeater.yaml`。

## 构建、验证与回滚

```bash
# 本地求值与构建
nix flake check path:/home/dot/.dotfiles/servers
nix build path:/home/dot/.dotfiles/servers#nixosConfigurations.repeater.config.system.build.toplevel --no-link

# 远程验证（先 test，确认 SSH、Nginx、EasyTier、Komari 及 user@995 正常后再 switch）
nixos-rebuild test --flake path:/home/dot/.dotfiles/servers#repeater --target-host dot@47.110.239.66 --sudo
nixos-rebuild switch --flake path:/home/dot/.dotfiles/servers#repeater --target-host dot@47.110.239.66 --sudo
```

回滚方式：保留远程 `/var/lib/secrets/` 旧环境文件作为过渡冗余；若新配置出现异常，可通过 `nixos-rebuild switch --rollback` 或在控制台选择上一代 `systemd-boot` 启动项恢复。
