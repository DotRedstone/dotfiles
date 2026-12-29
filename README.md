# Dotfiles of Dot

这是用户 `dot` 的个人 NixOS 系统和 Home Manager 配置文件。

根 Flake 管理桌面和 Mac mini，云服务器由 `servers/` 的独立 Flake 管理。第一次进入仓库时，先看 [仓库导航与改动路由](./docs/repository-map.md)。

## 核心架构

- **主机 (Host)**: `warden` (Redmi Book Pro 16 2024)
- **辅助主机 (Darwin)**: [`beacon`](./hosts/beacon/README.md) (Apple Silicon Mac mini，`nix-darwin` 无头节点)
- **用户 (User)**: `dot`
- **桌面环境**: [Niri](./docs/desktop-niri.md) + [DMS 2](./home/dot/desktop-shells/README.md)
- **输入法**: [Fcitx5 + Rime Ice](./docs/fcitx5-rime.md)（由 DMS 驱动 Matugen 渲染[主题模板](./docs/fcitx5-noctalia.md)）
- **存储方案**: [Btrfs + Impermanence](./docs/impermanence.md) (无状态根目录)
- **通知系统**: [QQ 原生通知，WeChat 使用自定义通知桥](./docs/notifications.md)

## 常用命令

| 命令 | 说明 |
| :--- | :--- |
| `hms` | 持部署锁应用主仓库的 Home Manager 配置 |
| `nrs` | 更新 NixOS 系统配置 (`sudo nixos-rebuild switch`) |
| `nix flake check .` | 验证 Flake 语法与结构 |

## 独立项目

WSL 的源码、镜像构建和日常更新统一在 [nixos-wsl](https://github.com/DotRedstone/nixos-wsl) 仓库维护。

## 文档指引

- [AGENTS.md](./AGENTS.md): 针对 AI 协作助手的技术规范指南。
- [仓库导航与改动路由](./docs/repository-map.md): 桌面、Mac mini、服务器、边缘 Worker 与文档的最短入口。
- [服务器 Flake](./servers/README.md): 云服务器的独立入口、主机清单与部署边界。
- [docs/](./docs/): 详细的功能模块文档：
  - [架构概览](./docs/architecture.md)
  - [桌面集成、视觉验收与回退](./docs/desktop-integration.md)
  - [日常维护](./docs/maintenance.md)
  - [Niri 桌面配置](./docs/desktop-niri.md)
  - [DMS 主题和布局](./docs/dms.md)
  - [输入法配置](./docs/fcitx5-rime.md)
  - [持久化存储](./docs/impermanence.md)
  - [密钥管理](./docs/secrets-sops.md)
  - [微信集成](./docs/wechat.md)
  - [通知链路](./docs/notifications.md)
  - [终端 (Ghostty)](./docs/terminal-ghostty.md)
  - [编辑器 (NixVim)](./docs/editor-nixvim.md)
  - [本机 Mihomo](./docs/mihomo.md)
  - [用户级 Mihomo 代理与独立 Chrome](./docs/box-proxy.md)
  - [应用列表](./docs/apps.md)
