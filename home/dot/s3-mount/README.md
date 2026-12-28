# Google Drive 资料目录

`drive.nix` 将云端 `openlist` 直挂到 `~/Cloud`。`folders.nix` 在 Drive 模式下另将根目录的 `Share` 挂到空的 `~/Share`。两个挂载分别使用私有套接字和缓存。Share 不改变云端共享权限。

| 本地目录 | 行为 |
| --- | --- |
| Documents、Pictures、Videos、Music、Archive | 本地保留文件，按同名目录双向同步。每轮结束 15 分钟后再次运行 |
| Backups | 每 30 分钟检查一次。静置满 10 分钟且没有打开的普通文件上传至 `Backups/Computers/warden/`，比对大小、SHA-256 和本地文件状态后才移除源文件。同名不同内容保留本地 |

双向同步仅处理 [规则表](./folders.rules) 中的常用文档、媒体、压缩包等类型。隐藏项、账号凭据类名称、开发目录、Codex 和已有的代理配置留在原处。脚本另用 Git、项目清单和 `.nosync` 标记识别本地工作区。排除规则不检查压缩包内容。云端原生 Google 文档、快捷方式和本地符号链接不参与同步。不要把待编辑文件或唯一需要本地保留的文件放进 Backups。

首轮先做两个方向的不可覆盖复制，再执行 `rclone check`，校验成功后建立 bisync 基线。之后两端的删除都会传播，冲突按 rclone 默认策略保留不同版本。单端拟删除的文件比例超过 20% 时，bisync 会中止该轮同步。各轮替换或删除的旧文件分别保存到本地 `~/.local/state/warden-sync/<目录>/versions/` 和云端 `Backups/Computers/warden-versions/`。历史版本不自动清理。同步不能替代独立备份。

## DMS 2 传输记录

`warden-drive-activity.service` 每两秒只读查询两处挂载的 RC，结合六个目录的本轮日志和状态，原子更新 `$XDG_RUNTIME_DIR/rclone-activity.json`。主挂载实时队列由插件读取，避免重复计算。采集器不启动同步，也不修改文件或写回队列。用 `systemctl --user status warden-drive-activity` 检查服务。停用采集器后，插件回退到主挂载记录。

用户私有的 `~/.local/state/warden-sync/activity.sqlite` 保留近 48 小时的文件基名、目录、方向、时间、字节、失败状态和去重标识。DMS 显示最近 30 条记录，另列最多 30 条失败。今日累计按本地日历统计已观测到的成功传输字节，排除校验、失败尝试和方向未知的记录。该值不包含协议开销。短传输可能只出现在历史中。采集开始前、服务停机或 RC 历史滚动时可能漏记。快照显示当日采集起点及当前来源可用性。

## 检查与恢复

- `systemctl --user list-timers 'warden-sync-*'` 查看计划。用 `systemctl --user start warden-sync-Music.service` 单独执行一轮。每轮详细日志和基线在用户私有目录 `~/.local/state/warden-sync/<目录>/`。
- 遇到冲突、批量删除保护或基线丢失时，先暂停对应 timer，保留两端副本、状态和日志。核对两端文件和旧版本，解决冲突后再恢复。不自动强制覆盖或重置基线。
- 切回旧代前先停计时器并等活动任务结束，确认两个挂载的写回和失败队列都为空。不要直接清理 VFS 缓存。回滚 Home Manager 不会撤销已发生的文件传输。
- 在本目录运行 `python3 -B test-folders.py` 可用临时本地目录验证首轮冲突保护、双向同步、两端历史版本、批量删除保护、开发目录排除和备份释放条件。`python3 -B test-activity.py` 验证传输统计、重复采样、跨日、失败保留和重试恢复。
