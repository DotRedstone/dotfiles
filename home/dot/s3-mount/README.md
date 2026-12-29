# Google Drive 资料目录

Drive 模式下，`folders.nix` 将根目录的 `Documents`、`Pictures`、`Share`、`Videos`、`Music` 和 `Archive` 分别挂到本机同名目录。各挂载使用独立的私有套接字和缓存。Share 沿用云端权限。请保留这些云端根目录，即使它们暂时为空。

`drive.nix` 提供 OAuth 模板和兼容入口。Drive 模式不再挂载 `~/Cloud`。Home Manager 仅在本地目录下补齐两个旧路径的符号链接，不覆盖同名文件。其他写入 `~/Cloud` 的内容留在本机。

| 本机兼容入口 | 实际位置 |
|---|---|
| `~/Cloud/gemini-bridge` | `~/Share/AI/Gemini/gemini-bridge` |
| `~/Cloud/02_Documents_Competitions/Coursework_Research/OA-DAMOS-Refs` | `~/Share/Collaboration/OA-DAMOS-Refs` |

| 本地目录 | 行为 |
| --- | --- |
| Music、Videos | 直接播放云端媒体，仅缓存写入，关闭文件后异步上传 |
| Documents、Pictures、Archive、Share | 按需缓存读写，单个挂载的缓存软上限为 4 GiB，最长闲置时间为 24 小时 |
| Backups | 每 30 分钟检查一次。静置满 10 分钟且没有打开的普通文件上传至 `Backups/Computers/warden/`，比对大小、SHA-256 和本地文件状态后才移除源文件。同名不同内容保留本地 |

不要把待编辑文件或唯一需要本地保留的文件放进 Backups。旧双向同步的过滤规则、基线和历史版本仅用于迁移核对，当前没有双向同步计时器。

## 直挂目录

用 `findmnt -M ~/Archive` 确认挂载，服务名为 `warden-archive.service`，其他同名挂载按目录名小写替换。直挂不使用双向同步过滤规则和历史版本目录，删除会直接影响 Drive。离线、长时间录制或处理私有文件时先写入本地目录。关闭文件后，用 `rclone rc --unix-socket "$XDG_RUNTIME_DIR/warden-archive/rc.sock" vfs/stats` 检查写回。确认无排队、上传和错误且云端内容校验通过，再移除本地原件。

从双向同步迁移时，先停用对应计时器并等待任务结束，逐项比对两端路径、大小和哈希。将原目录和同步状态移到挂载点外，单独保留被排除的本地文件，再在空目录启动直挂。回退前先核实写回完成，停止挂载服务并确认已卸载。恢复原目录并核对迁移后云端新增、修改和删除的内容；两端与原基线一致时才能复用原状态。不要用空目录启动旧双向同步任务。

### Documents 与本地工作区

`warden-documents.service` 在空的持久化绑定目录上挂载 Drive 的 Documents，保留至少 5 GiB 可用空间作为 VFS 缓存回收目标。目录缓存时间为 1 分钟。使用 `stat -f -c %T ~/Documents` 确认可见层为 `fuse`，再检查私有套接字和云端文件。

`folders.nix` 列出的本地入口（如 Codex、Local、代理配置及已有开发目录）通过只读的临时链接层指向 `~/Local/Documents/` 下的同名目录。链接目标可写，工作区内容不进入 Drive。用 `readlink -f ~/Documents/Codex` 检查目标。不要在 Drive 创建与这些入口同名的文件或目录，也不要把不可信的 `.rclonelink` 文件放入 Documents。其他路径直接写入 Drive，包含隐藏文件、源码和临时文件。私有文件请直接放入 `~/Local/Documents/`。直挂前保留的本地副本不会跟随云端更新。

### Pictures 与本地壁纸

`~/Pictures` 在系统持久化绑定挂载上叠加 Drive。启动前检查底层挂载和空目录，离线期间有本地文件时拒绝覆盖。`findmnt -T ~/Pictures -o TARGET,FSTYPE` 可同时列出 Btrfs 和 `fuse.rclone`，用 `stat -f -c %T ~/Pictures` 确认可见层为 `fuse`。叠挂也可能传播至持久化源路径，不能用该路径绕过云盘访问本地文件。若仅有 Btrfs，先将本地文件移到安全位置并核对，再启动 `warden-pictures.service`。不要卸载底层绑定挂载。

VFS 缓存可能被回收。需要断网使用的图片请另存至本地 `~/Wallpapers`，并从该目录选择壁纸。该目录不参与同步，`~/Pictures/Wallpapers` 仍是云端目录。停用直挂前须检查写回状态，恢复双向同步时先在底层空目录还原原件并复核两端。

## DMS 2 云盘监控

`warden-drive-activity.service` 每两秒查询六个直挂的私有 RC 和一个归档任务的本机状态，原子更新 `$XDG_RUNTIME_DIR/rclone-monitor.json` 和 `rclone-activity.json`。DMS 以 `~/Share` 为主入口，约定的 `rclone-monitor/rc.sock` 指向同一运行目录下的 `warden-share/rc.sock`。插件直接读取 Share 的队列和容量，采集器补充其他五个入口的实时活动，避免重复计数。插件的刷新和限速操作只作用于 Share。采集器不会启动同步或修改写回队列。

本机插件项目位于 `~/Projects/dms-plugin-rclone`。激活时补齐缺失的插件链接和默认挂载路径，保留已配置的连接和插件启用状态。检查 `dms ipc call plugins status rclone`、`dms ipc call widget list` 和 `systemctl --user status warden-drive-activity`。使用自动连接时挂载路径为 `~/Share`，地址留空。首次迁移时，内容与已知临时配置完全匹配的 systemd 覆盖文件会在原目录改名为 `*.conf.retired`，已修改的覆盖文件需单独核对。

用户私有的 `~/.local/state/warden-sync/activity.sqlite` 保留近 48 小时的文件基名、目录、方向、时间、字节、失败状态和去重标识。DMS 显示最近 30 条记录，另列最多 30 条失败。今日累计按本地日历统计已观测到的成功传输字节，排除校验、失败尝试和方向未知的记录。该值不包含协议开销。短传输可能只出现在历史中。采集开始前、服务停机或 RC 历史滚动时可能漏记。快照显示当日采集起点及当前来源可用性。

## Dolphin 传输角标

`warden-drive-activity.service` 复用六个直挂的 RC 数据，为 Share 补查 `core/stats`，每轮原子替换私有快照 `$XDG_RUNTIME_DIR/warden-drive-badges.json`。快照只包含时间戳和状态表，键为相对主目录路径的 UTF-8 SHA-256 摘要，包含挂载目录名。最多保留 8192 项，超限时先舍弃完成提示。路径摘要可用于匹配已知文件名，仍按用户私有数据处理。

[Dolphin 覆盖插件](../dolphin/cloud/overlay.cpp) 通过现有包装器的 `QT_PLUGIN_PATH` 加载，仅读取本机快照，不遍历云盘。进入受支持的路径后每 1.5 秒检查更新。快照缺失、超过 10 秒或状态未知时留空。目录汇总子项，失败优先于传输，其次为等待和完成。Backups 和其他目录不参与，旧版 Cloud 网关的告警与待写回提示单独处理。

| 角标 | 含义 |
| --- | --- |
| 三点 | 等待上传 |
| 上箭头、下箭头 | 正在上传、正在下载 |
| 双箭头 | 同时上传和下载，或传输方向未知 |
| 感叹号 | 失败或队列重试。历史失败最多提示 5 分钟，挂载级错误只标在根目录 |
| 对勾 | 最近 6 秒内观察到方向明确、非空且已传字节等于大小的成功事件。部分读取和校验不计入 |

短传输可能只出现完成提示。无角标或出现对勾都不能证明目录已同步或可安全卸载。卸载前仍需核对实际挂载、VFS 写回和失败队列。

[MonetCraft B 版资源](../dolphin/cloud/badges/) 随插件安装到 `share/warden-transfer`，由 Qt 基底亮度选择深浅两套 SVG。调整时在隔离窗口以 64 档 1× 和 22 档 125% 检查文件、文件夹的六种状态及无活动留空。小档覆盖区约为 10 个物理像素，需检查双箭头和三点的辨识度。

## 检查与恢复

- `systemctl --user list-timers 'warden-sync-*'` 只应列出 Backups。检查 `systemctl --user status warden-documents.service` 和 `rclone rc --unix-socket "$XDG_RUNTIME_DIR/warden-documents/rc.sock" vfs/stats`。
- 若回退到含 Documents 双向同步的旧配置，先停用原计时器并保护本地副本。未核对两端和基线前，不得在空目录或直挂目录上恢复同步。
- 切回旧代前先停计时器并等活动任务结束，确认所有挂载的写回和失败队列都为空。不要直接清理 VFS 缓存。回滚 Home Manager 不会撤销已发生的文件传输。
- 在本目录运行 `python3 -B test-folders.py` 可用临时本地目录验证首轮冲突保护、双向同步、两端历史版本、批量删除保护、开发目录排除和备份释放条件。`python3 -B test-activity.py` 验证主入口、断挂状态、队列去重、传输统计、跨日及失败恢复。
- 在本目录运行 `python3 -B test-badges.py` 验证状态优先级、同名路径、断挂及采集失败。插件构建时的 `checkcloud` 检查六态资源、空闲项、远程 URL 和原有网关行为。
