# 日常维护 (Maintenance)

## 常用操作指令

| 任务 | 命令 | 别名 |
| :--- | :--- | :--- |
| **部署用户配置** | `home-manager switch --flake .#dot@warden` | `hms` |
| **部署系统配置** | `sudo nixos-rebuild switch --flake .#warden` | `nrs` |
| **验证用户配置** | `home-manager build --flake .#dot@warden` | - |
| **验证系统配置** | `sudo nixos-rebuild dry-run --flake .#warden` | - |
| **语法检查** | `nix flake check .` | - |
| **重载输入法** | `fcitx5 -r -d` | - |
| **重置桌面 Shell** | `systemctl --user restart dms.service` | - |

## 何时需要 Reboot？

通常情况下，NixOS 的 `switch` 操作可以实时生效，但在以下场景中需要重启系统：
1. 更新了 **内核 (Kernel)**。
2. 修改了 **引导加载程序 (Bootloader)** 配置。
3. 更新了涉及 **GPU 驱动** 或核心 **系统库 (glibc)** 的改动。
4. 修改了磁盘挂载点或 Btrfs 子卷结构。

## Warden 散热档位

`powerprofilesctl get` 显示请求的电源档位。用 `journalctl -b -u xiaomi-fan-power-sync`
核对固件热策略回读和写入错误。TM2309 的 `bitland_mifs` 转速、温度可能始终为零，
不能据此判断风扇停转。CPU 温度以 `coretemp` 的 `Package id 0` 为准。
档位映射见[散热同步脚本](../modules/system/hardware/xiaomi-fan-power-sync.py)。

## Git 提交规范

提交类型、中文描述、范围与验证要求统一见
[AGENTS.md 的提交格式](../AGENTS.md#提交格式)。

## 回滚与风险提示

- **引导回滚**: 若系统更新后无法启动，在 systemd-boot 引导菜单中选择上一代配置。
- **Impermanence 风险**: 在修改 `modules/system/persistence/` 之前，务必通过 `dry-run` 确认挂载点逻辑正确。若错误配置了持久化路径，可能会导致 `/persist` 目录权限混乱。

相关链接：
- [持久化存储](./impermanence.md)
- [架构概览](./architecture.md)
