# 图形会话应用预热

在 [apps.nix](./apps.nix) 调整 `programs.appPrewarm.enable`、各应用的 `enable` 和 `delay`。延时从图形会话中定时器启动时算起，单位为秒，精度为 1 秒。各应用独立触发，退出图形会话时停止调度。

- `standby` 由应用提前准备窗口。[Dolphin](../../../docs/apps.md) 唤出后通过服务的 `reload` 补位，另有一次索引检查，`cacheDelay` 必须小于 `delay`。关闭此项预热也会移除启动器中的待命查询。
- `daemon` 由应用启动或复用无窗口进程。[Ghostty](../../../docs/terminal-ghostty.md) 由 Niri 持有，关闭预热只取消登录启动，保留已有终端和快捷键的单实例行为。
- `prefetch` 只将列出的普通文件读入可回收的页缓存，每个文件最多读取前 64 MiB。任务使用低优先级，超时为 30 秒。选择实际二进制或资源文件，避免只读取包装脚本。

[Zen](../zen-browser/standby.py) 每次登录准备一次。Niri 临时将新建的 Zen 窗口放到单独工作区，准备完成后撤销规则。未运行时保留浏览器的会话恢复，已运行时另开空白窗口。待命窗口可在概览中看到，恢复的其他窗口留在原工作区。`Super+W` 将待命窗口移到当前工作区并聚焦。如果它已被使用、移动或关闭，则按常规方式启动。后续按键正常开窗，退出浏览器后不会自动重启。

用 `journalctl --user -b -u warden-zen-standby.service` 查看准备结果。停止服务只解除待命，不关闭窗口。改回 `mode = "prefetch"` 后重新应用 Home Manager，可恢复[文件预读](../zen-browser/profile.nix)。

新应用需要常驻或待命时，在所属应用模块中定义 `programs.appPrewarm.apps.<name>.daemon` 或 `.standby`。提供 `description`、`timerDescription` 和可重复调用的 `start`，待命还需提供只清理隐藏实例的 `stop`。共用的服务与定时器由 [manager.nix](./manager.nix) 生成。

在仓库根目录运行 `home-manager build --flake .#dot@warden`。应用后可用 `systemctl --user list-timers --all 'warden-*-prewarm.timer' 'warden-*-standby.timer'` 检查调度，再按应用文档检查实际实例。一次性服务执行完毕后可以是 inactive。回退时恢复清单并重新应用 Home Manager。
