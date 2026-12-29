# 日常维护 (Maintenance)

## 常用操作指令

验证命令使用当前工作树。以下 Fish 缩写固定使用主仓库 `~/.dotfiles`，执行前检查主线和待部署差异。

| 任务 | 命令或说明 | 主仓库 Fish 缩写 |
| :--- | :--- | :--- |
| **部署用户配置** | [持锁切换与回退](./desktop-integration.md#部署与回退) | `hms` |
| **部署系统配置** | 立即切换或重启后启用 | `nrs` 或 `nrb` |
| **验证用户配置** | `home-manager build --flake .#dot@warden` | - |
| **验证系统配置** | `sudo nixos-rebuild dry-run --flake .#warden` | - |
| **Flake 求值与检查** | `nix flake check .` | - |
| **重载输入法** | `fcitx5 -r -d` | - |
| **重启桌面 Shell（仅在已解锁时）** | `systemctl --user restart dms.service` | - |

## Warden 本机构建与桌面调度

Fish 的 `nrs`、`nrb`、`hms` 通过 `warden-build` 在独立的用户 scope 中运行。
在 Orca 终端中可用 `warden-build make -j4` 或 `warden-build nix build` 只调整本次任务。
客户端调度和部署互斥相互独立。只有新版 `hms` 缩写包含桌面部署锁。用户服务管理器不可用时，包装器直接运行原命令。

[用户调度配置](../home/dot/maintenance/scheduling.nix) 为客户端设置 CPUWeight 25，
为 Niri 和 Fcitx5 设置 300，为 DMS 设置 150。
[系统 Nix 配置](../modules/system/nix/settings.nix) 单独调整守护进程及其构建子进程。
权重仅在同级控制组竞争 CPU 时分配相对份额，保留自动选核，不设置 CPU 配额或频率上限。
可用 `systemctl --user show niri dms app-org.fcitx.Fcitx5@autostart.service -p Slice -p CPUWeight`
和 `systemctl show nix-daemon -p Slice -p CPUWeight` 核对。

## Warden 云盘写回

默认使用 [Drive 分目录挂载](../home/dot/s3-mount/README.md)。DMS 主入口为 `~/Share`，`~/Cloud` 只保留兼容链接。OAuth 配置由 [SOPS](secrets-sops.md) 渲染，运行期副本和套接字位于各服务的私有运行目录。

从六盘直挂切换后端或回退世代前，暂停写入并关闭待写回文件。当前只有 Backups 归档计时器。先暂停该计时器，确认旧的 `warden-sync-Documents.timer` 已停用，等待两项任务结束。以下只读检查逐盘验证可见挂载及独立的 VFS 写回状态，Share 的统计只代表自身。

```bash
(
  set -euo pipefail
  systemctl --user list-units --all --plain --no-legend warden-sync-{Documents,Backups}.{timer,service} |
    awk '$3 != "inactive" { print $1, $3; busy=1 } END { exit busy }'
  for name in Share Pictures Music Videos Archive Documents; do
    printf '检查 %s\n' "$name"
    findmnt -rn -M "$HOME/$name" -t fuse.rclone >/dev/null
    [[ $(stat -f -c %T "$HOME/$name") == fuse ]]
    timeout 10s rclone rc --unix-socket "${XDG_RUNTIME_DIR:?}/warden-${name,,}/rc.sock" vfs/stats |
      jq -es 'length == 1 and (.[0].diskCache | [.uploadsQueued, .uploadsInProgress, .erroredFiles] == [0, 0, 0])' >/dev/null
  done
  echo '六个挂载的 VFS 写回检查通过'
)
```

未通过就停止切换。挂载或套接字不可达、统计缺失、仍在排队或上传、有失败文件时，保留缓存，排查后重查六盘。通过后仍须另行核对重要文件的云端内容。Documents 和 Pictures 下层的 Btrfs 绑定挂载应保留。

首次从旧版 Documents 双向同步迁移时，先停用旧计时器并等任务结束，按[迁移与恢复步骤](../home/dot/s3-mount/README.md#直挂目录)保留原件和基线，直挂后再验六盘。回退到旧同步版本前，先防止旧计时器随激活自动启动。卸载直挂、恢复本地副本并核对两端与基线前，禁止在空目录或直挂目录上运行旧同步。

后端由 [云盘模块](../home/dot/s3-mount/default.nix) 的 `warden.cloud.backend` 选择。回退到 `"s3"` 时，构建和写回检查通过后停止当前直挂，保留并移走本地 Cloud 兼容目录，确认挂载点为空后再[持锁激活 Home Manager](./desktop-integration.md#部署与回退)。将 DMS 连接切到 `~/Cloud`。仅 S3 模式使用本机上传通知和 `warden-cloud-status.timer` 检查网关。S3 本机队列清空只代表网关已接收。切回 `"drive"` 前核对网关和云端状态，卸载 S3 后再恢复兼容目录。两个后端不共用缓存，切换不会迁移待写回文件。

## AI 工具用量

`python3 scripts/ai-usage-summary.py --local-only` 仅统计本机记录，`--models` 展开各模型用量。
默认还读取 `$XDG_STATE_HOME/ai-usage-summary/baseline.json`，未设置状态目录时使用
`~/.local/state`。文件不存在时只统计本机。该文件包含个人用量，应保留在仓库外，权限设为 `0600`。

`codex_total` 是含本机记录的累计下限，差额按 `cloud_model` 归类，未指定时记为 `unknown`。
`hopper_dsh` 的 `calls`、`range`（起止日期以 ` ~ ` 分隔）和 `models`（模型到用量的映射）
用于叠加与本机无重叠的历史统计。脚本不会联网刷新这些数值。

## 远程主机

Fish 的 `deploy-server` 使用 nh，`rebuild-server` 使用 nixos-rebuild。两者默认执行
`test`，会立即临时激活远端配置。仅做求值时使用[服务器验证命令](../servers/AGENTS.md#验证与部署命令)。

| 命令缩写 | Flake 目录 |
| --- | --- |
| `nrs-repeater` | `~/.dotfiles/servers` |
| `nrs-conduit`、`nrs-hopper` | Fish 变量 `DOTFILES_SERVER_OVERLAY` 指向的私有 Flake 绝对路径 |

私有目录示例设置为 `set -gx DOTFILES_SERVER_OVERLAY /path/to/private-overlay`，
请替换为已审查且锁定正确修订的私有仓库。仓库内的合成示例只用于求值。
部署前先核对[服务器清单](../servers/inventory/README.md)和恢复路径，保留现有 SSH 会话。
测试后通过第二条 SSH 连接检查服务与监听端口，验收后才在主机名后追加
`--switch` 持久切换。测试失败时用原会话重新激活已记录的上一代系统。

## 自动检查

[GitHub Actions](../.github/workflows/check.yml) 在 PR、主分支推送和手动触发时
检查脚本、仓库内容与所有 Nix 文件的语法，运行暂存区、根目录交换和快捷键回归测试，并求值 Warden、Home Manager 和
Beacon 的构建路径。桌面检查还包括 DMS 补丁引用、独立 Warden UI 构建、双缩放离屏测试及 Matugen 模板路径。服务器依赖私有输入，完整求值在具备相应访问权限的环境中单独执行。

## 何时需要 Reboot？

通常情况下，NixOS 的 `switch` 操作可以实时生效，但在以下场景中需要重启系统：
1. 更新了 **内核 (Kernel)**。
2. 修改了 **引导加载程序 (Bootloader)** 配置。
3. 更新了涉及 **GPU 驱动** 或核心 **系统库 (glibc)** 的改动。
4. 修改了磁盘挂载点或 Btrfs 子卷结构。

## Warden 扩展坞网口

[主机规则](../hosts/warden/usb-dock.nix)在 USB 枚举时停用指定集线器 1 号下行端口的 AX88179A，
保留集线器和其他网卡。同型号、同版本且内部接线相同的扩展坞也会匹配。
部署后，待扩展坞上的存储设备安全卸载、其他外设空闲时再重插，或等下次开机。
用 `lsusb -t` 定位网卡，核对对应 USB 设备的 `authorized` 为 `0`、`power/control` 为 `auto`。
实际休眠状态以 `power/runtime_status` 为准。恢复网口时移除该模块的导入，重新部署并重插扩展坞。

## Warden 电池养护

TM2309 默认使用固件的 80% 养护模式。顶栏电池或控制中心的电池详情提供“临时充满”，
只在接电时可用，拔电或重新启动后恢复养护。超过 80% 时不会主动放电。
用 `warden-charge status` 回读模式，`warden-charge full` 允许本次充满，
`warden-charge protect` 恢复养护。DMS 通用电量提醒不控制该固件开关。

[系统服务](../modules/system/hardware/xiaomi-charge.nix)按供电变化及恢复事件同步。
[固件助手](../modules/system/hardware/xiaomi-charge.py)与风扇助手共用互斥锁。
更新 BIOS 或切换到提供原生电池接口的内核后，先核对接口再启用写入。
此机型的 WMAA 电池功能与部分驱动的 `kb_mode` 复用编号，不用该节点控制键盘灯。
用 `journalctl -b -u 'warden-charge-*'` 排查错误。回退前先接电恢复原有模式并回读，
再切换到旧系统和 Home Manager 世代，单独回退系统无法撤销固件状态。

## Warden 散热档位

进入图形环境时，`power-profile-auto.service` 在电源守护进程就绪后按供电状态切档。
插拔电源时由 udev 再次触发，接电使用 `balanced`，离电使用 `power-saver`。
若开机档位异常，用 `journalctl -b -u power-profile-auto -u power-profiles-daemon`
检查本次启动是否跳过切档。该服务执行一次后正常退出。

GameMode 结束游戏时按当前供电状态恢复档位，离电恢复省电与静音，接电或无法读取供电状态时恢复平衡。
离电退出不额外禁用睿频，以免影响再次接电。显式运行 `gaming-power-mode balanced` 仍可手动选择平衡档。

接电长任务可用 `powerprofilesctl launch --profile power-saver -- 命令 参数`
临时请求整机省电，命令退出时释放请求。该操作也会影响前台应用，适用于允许降低吞吐量的任务。
用 `powerprofilesctl list-holds` 检查尚未释放的请求。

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
