# Repeater 迁移与恢复说明

`repeater` 是运行 NixOS 26.05 的阿里云 ECS（`x86_64-linux`），由 `servers/hosts/repeater/` 声明式管理。

## 磁盘与启动

- 引导方式：UEFI + `systemd-boot`（`boot.loader.efi.canTouchEfiVariables = false`）
- 磁盘布局（`hosts/repeater/disko.nix`）：`/dev/vda`
  - `/dev/vda1`：1G `vfat`，挂载 `/boot`
  - `/dev/vda2`：39G `ext4`，挂载 `/`
- 平台：`profiles/qemu-guest.nix`，串口参数 `console=tty0 console=ttyS0,115200n8`

## 声明式服务与数据目录

具体监听地址与端口以 `servers/hosts/repeater/` 对应 Nix 模块为准，文档不再展开明文端口。

| 服务 | 状态与数据目录 | 说明 |
| --- | --- | --- |
| `easytier-repeater` | `/var/lib/easytier` | 固定 EasyTier 2.4.5；已移除退役节点 `target` |
| `nginx` | `/var/lib/acme` | ACME DNS-01 (Cloudflare)，承担 HTTP/HTTPS 反向代理与 TCP/UDP 流转发 |
| `komari-server` | `/var/lib/komari/data/komari.db` | 每日 03:20 UTC 备份至 `/var/backup/komari`（保留 30 天） |
| `komari-agent` | — | 上报本机指标至本机 Komari 服务端 |
| `coding2api` | `/var/lib/coding2api` | 多提供商 API 网关，首次启动生成 `app_secret.env` |
| `hydro` / `go-judge` | `/var/lib/hydro` | Hydro OJ 服务端与沙盒判题机，前端预构建产物同步至 `/var/lib/hydro/app` |
| `mongodb` | `/var/lib/mongodb` | 仅监听本机回环地址，承载 Hydro 数据存储 |
| `user@995` (`astrbot`) | `/var/lib/astrbot` | 用户级 systemd linger 服务；系统层保留 `uid/gid 995` |

Coding2API 的软件包固定在 [coding2api.nix](../packages/coding2api.nix)。软件包补丁在新工作线程打开 SQLite 连接前回收已退出线程的连接，防止文件描述符耗尽。更换上游版本时，用临时库验证线程反复退出后数据库描述符数量有界，再部署并检查 `/healthz`。

## 密钥与 SOPS

- 密钥文件：`servers/secrets/repeater.yaml`（由工作站恢复公钥与 `repeater` SSH host key 派生的 age 公钥共同加密）。
- 包含键：`acme/CF_DNS_API_TOKEN`、`easytier/ET_NETWORK_SECRET`、`easytier/ET_MULTI_THREAD`、`easytier/ET_BIND_DEVICE`、`komari/KOMARI_TOKEN`。
- 重建机器时需保留 `/etc/ssh/ssh_host_ed25519_key`，否则无法解密 `secrets/repeater.yaml`。

## 构建、验证与回滚

```bash
# 本地求值与构建
nix flake check path:/home/dot/.dotfiles/servers
nix build path:/home/dot/.dotfiles/servers#nixosConfigurations.repeater.config.system.build.toplevel --no-link

# 远程验证（先 test，确认 SSH、Nginx、EasyTier、Komari、Hydro 及 user@995 正常后再 switch）
nixos-rebuild test --flake path:/home/dot/.dotfiles/servers#repeater --target-host dot@<repeater-host> --sudo
nixos-rebuild switch --flake path:/home/dot/.dotfiles/servers#repeater --target-host dot@<repeater-host> --sudo
```

回滚方式：保留远程 `/var/lib/secrets/` 旧环境文件作为过渡冗余；若新配置出现异常，可通过 `nixos-rebuild switch --rollback` 或在控制台选择上一代 `systemd-boot` 启动项恢复。
