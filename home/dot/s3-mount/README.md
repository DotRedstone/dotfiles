# Google Drive 资料目录

Drive 模式下，`folders.nix` 将根目录的 `Pictures`、`Share`、`Videos`、`Music` 和 `Archive` 分别挂到本机同名目录。各挂载使用独立的私有套接字和缓存。Share 沿用云端权限。请保留这些云端根目录，即使它们暂时为空。

`drive.nix` 提供 OAuth 模板和兼容入口。Drive 模式不再挂载 `~/Cloud`。Home Manager 仅在本地目录下补齐两个旧路径的符号链接，不覆盖同名文件。其他写入 `~/Cloud` 的内容留在本机。

| 本机兼容入口 | 实际位置 |
|---|---|
| `~/Cloud/gemini-bridge` | `~/Share/AI/Gemini/gemini-bridge` |
| `~/Cloud/02_Documents_Competitions/Coursework_Research/OA-DAMOS-Refs` | `~/Share/Collaboration/OA-DAMOS-Refs` |

| 本地目录 | 行为 |
| --- | --- |
| Music、Videos | 直接播放云端媒体，仅缓存写入，关闭文件后异步上传 |
| Pictures、Archive、Share | 按需缓存读写，单个挂载的缓存软上限为 4 GiB，最长闲置时间为 24 小时 |
| Documents | 本地保留文件，按同名目录双向同步。每轮结束 15 分钟后再次运行 |
| Backups | 每 30 分钟检查一次。静置满 10 分钟且没有打开的普通文件上传至 `Backups/Computers/warden/`，比对大小、SHA-256 和本地文件状态后才移除源文件。同名不同内容保留本地 |

双向同步仅处理 [规则表](./folders.rules) 中的常用文档、媒体、压缩包等类型。隐藏项、账号凭据类名称、开发目录、Codex 和已有的代理配置留在原处。脚本另用 Git、项目清单和 `.nosync` 标记识别本地工作区。排除规则不检查压缩包内容。云端原生 Google 文档、快捷方式和本地符号链接不参与同步。不要把待编辑文件或唯一需要本地保留的文件放进 Backups。

首轮先做两个方向的不可覆盖复制，再执行 `rclone check`，校验成功后建立 bisync 基线。之后两端的删除都会传播，冲突按 rclone 默认策略保留不同版本。单端拟删除的文件比例超过 20% 时，bisync 会中止该轮同步。各轮替换或删除的旧文件分别保存到本地 `~/.local/state/warden-sync/<目录>/versions/` 和云端 `Backups/Computers/warden-versions/`。历史版本不自动清理。同步不能替代独立备份。

## 直挂目录

用 `findmnt -M ~/Archive` 确认挂载，服务名为 `warden-archive.service`，其他同名挂载按目录名小写替换。直挂不使用双向同步过滤规则和历史版本目录，删除会直接影响 Drive。离线、长时间录制或处理私有文件时先写入本地目录。关闭文件后，用 `rclone rc --unix-socket "$XDG_RUNTIME_DIR/warden-archive/rc.sock" vfs/stats` 检查写回。确认无排队、上传和错误且云端内容校验通过，再移除本地原件。

从双向同步迁移时，先停用对应计时器并等待任务结束，逐项比对两端路径、大小和哈希。将原目录和同步状态移到挂载点外，单独保留被排除的本地文件，再在空目录启动直挂。回退前先核实写回完成，停止挂载服务并确认已卸载。恢复原目录并核对迁移后云端新增、修改和删除的内容；两端与原基线一致时才能复用原状态。不要用空目录启动旧双向同步任务。

### Pictures 与本地壁纸

`~/Pictures` 在系统持久化绑定挂载上叠加 Drive。启动前检查底层挂载和空目录，离线期间有本地文件时拒绝覆盖。`findmnt -T ~/Pictures -o TARGET,FSTYPE` 可同时列出 Btrfs 和 `fuse.rclone`，用 `stat -f -c %T ~/Pictures` 确认可见层为 `fuse`。叠挂也可能传播至持久化源路径，不能用该路径绕过云盘访问本地文件。若仅有 Btrfs，先将本地文件移到安全位置并核对，再启动 `warden-pictures.service`。不要卸载底层绑定挂载。

VFS 缓存可能被回收。需要断网使用的图片请另存至本地 `~/Wallpapers`，并从该目录选择壁纸。该目录不参与同步，`~/Pictures/Wallpapers` 仍是云端目录。停用直挂前须检查写回状态，恢复双向同步时先在底层空目录还原原件并复核两端。

## DMS 2 云盘监控

`warden-drive-activity.service` 每两秒查询五个直挂的私有 RC 和两个定时任务的本机状态，原子更新 `$XDG_RUNTIME_DIR/rclone-monitor.json` 和 `rclone-activity.json`。DMS 以 `~/Share` 为主入口，约定的 `rclone-monitor/rc.sock` 指向同一运行目录下的 `warden-share/rc.sock`。插件直接读取 Share 的队列和容量，采集器补充其他四个入口的实时活动，避免重复计数。插件的刷新和限速操作只作用于 Share。采集器不会启动同步或修改写回队列。

本机插件项目位于 `~/Projects/dms-plugin-rclone`。激活时补齐缺失的插件链接和默认挂载路径，保留已配置的连接和插件启用状态。检查 `dms ipc call plugins status rclone`、`dms ipc call widget list` 和 `systemctl --user status warden-drive-activity`。使用自动连接时挂载路径为 `~/Share`，地址留空。首次迁移时，完全匹配旧临时配置的两个 systemd 覆盖文件会在原目录改名为 `*.conf.retired`，已修改的覆盖文件需单独核对。

用户私有的 `~/.local/state/warden-sync/activity.sqlite` 保留近 48 小时的文件基名、目录、方向、时间、字节、失败状态和去重标识。DMS 显示最近 30 条记录，另列最多 30 条失败。今日累计按本地日历统计已观测到的成功传输字节，排除校验、失败尝试和方向未知的记录。该值不包含协议开销。短传输可能只出现在历史中。采集开始前、服务停机或 RC 历史滚动时可能漏记。快照显示当日采集起点及当前来源可用性。

## 检查与恢复

- `systemctl --user list-timers 'warden-sync-*'` 查看计划。用 `systemctl --user start warden-sync-Documents.service` 单独执行一轮。每轮详细日志和基线在用户私有目录 `~/.local/state/warden-sync/<目录>/`。
- 遇到冲突、批量删除保护或基线丢失时，先暂停对应 timer，保留两端副本、状态和日志。核对两端文件和旧版本，解决冲突后再恢复。不自动强制覆盖或重置基线。
- 切回旧代前先停计时器并等活动任务结束，确认所有挂载的写回和失败队列都为空。不要直接清理 VFS 缓存。回滚 Home Manager 不会撤销已发生的文件传输。
- 在本目录运行 `python3 -B test-folders.py` 可用临时本地目录验证首轮冲突保护、双向同步、两端历史版本、批量删除保护、开发目录排除和备份释放条件。`python3 -B test-activity.py` 验证主入口、断挂状态、队列去重、传输统计、跨日及失败恢复。
