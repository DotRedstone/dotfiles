# Warden 山湖壁纸

原稿来自 [Warden-Live 原始设计包](../../../../../modules/system/desktop/warden-live/README.md#素材来源)的 Dawn、Noon、Sunset、Night 静态矢量稿。桌面版保留山湖轮廓和分色，减弱星光及顶栏、Dock 下方的明暗变化，将正午太阳移到右峰上方，给上方居中的时钟留空。

打开 [离线预览](preview.html) 可在两屏同步选景，点击「跟随本地时间」或重新加载即可回退。占位条和时钟仅用于检查构图。[四景对照](comparison.png) 左列为 16:10，右列为 16:9。按 DMS 的 Fill 居中覆盖，内屏左右各裁约 5%，外屏完整显示。未读取个人布局。

在本目录执行以下命令。生成器只读原稿，覆盖本目录四张 3840×2160 PNG 和对照图，需要 Python 3 和 rsvg-convert。

```sh
python3 render.py
TZ=Asia/Shanghai node --test *.test.js
TZ=UTC node --test *.test.js
node scene.js
```

## 可选调度

[schedule.nix](schedule.nix) 默认关闭。离线预览不需要导入模块。启用选项后提供四张稳定路径的图片、命令和用户定时器。首次接管还需显式执行 `warden-wallpaper start`。没有启用记录时定时任务直接退出。

| 子命令 | 行为 |
| --- | --- |
| `start` | 保存当前单图路径，按本地时间切换或继续已暂停的调度 |
| `tick` | 已启用时核对当前时段，相同图片不重复设置 |
| `cancel` | 立即暂停调度，不换图，保留原图记录 |
| `restore` | 先暂停，仅在仍持有当前图片且原图可读时恢复，确认成功后清空记录 |
| `forget` | 放弃恢复记录并停止调度，不操作 DMS。仅在已另选壁纸且无需恢复时使用 |

DMS 启动后延迟 15 秒检查一次。systemd 用户定时器使用本地 05、08、17、20 时及系统时钟、时区变化事件。休眠跨过日历边界时唤醒后只处理当前时段，不唤醒机器。同一时段内恢复无需轮询。DMS 未就绪时跳过，等待下次触发或手动执行 `tick`。

**关闭选项前**先执行 `warden-wallpaper restore` 并确认原图可用。若已手动换图，保留手动结果并执行 `forget`。直接移除模块会移除受管图片链接，且不会清除用户状态。遇到异常可先执行 `cancel`。原图路径和最近一次确认记录保存在 `$XDG_STATE_HOME/warden-wallpaper/owner.json`（默认位于 `~/.local/state`），命令通过 flock 串行化，写入前先原子保存暂停状态。IPC 超时后不认领未确认的图片。

## 接入与保护范围

由桌面入口导入 `./warden/wallpaper/schedule.nix`。将 `config.warden.wallpaper.enable` 作为默认值为 false 的 `enableLake` 参数传至 `dms-package.nix`，在现有界面补丁之后加入以下构建步骤。不要单独无条件安装 IPC 补丁。

```nix
${lib.optionalString enableLake ''
  cp ${./warden/wallpaper/guard.js} "$ui/Services/WardenLake.js"
  apply_ui_patch ${./warden/wallpaper/guard.patch}
''}
```

DMS 2 的 9f39bde 版本中，`Services/WallpaperCyclingService.qml` 的原生 `wallpaper get` 不返回轮播、明暗和修订信息，`set` 会清空轮播目录，`setFor` 还可能开启分屏。调度仅使用可选的 `wardenLake inspect` 和 `swap`。后者在同一次 QML 调用中复核实例、路径、修订号和模式，再调用 `SessionData.setWallpaper`。缺少补丁、加载失败、轮播目录非空、分屏或明暗路径有残留时都不写。仅支持可读的本地 PNG、JPEG、WebP、BMP 单图。

手动换图后下一次检查会暂停。同一 DMS 实例中换走又换回也会因修订号变化而拒绝接管。重启后只接受与上次确认路径相同且修订号为 1 的首次加载。跨实例无法区分离线期间重新选择同一路径或替换同名文件，需保留手动选择时先取消调度。离线测试以合成 IPC 验证状态变化，不能证明真实服务就绪时间、持久化结果或显示效果。

## 壁纸取色

`Modules/WallpaperBackground.qml` 通过 `Common/Theme.qml` 将 Fill 映射为 PreserveAspectCrop。setWallpaper 保存后请求生成系统主题。动态主题按 matugenTargetMonitor 或首屏选图，Matugen 可用时通过 dms matugen queue 生成，受方案、智能模式、用户模板和 [Warden 色板补丁](../palette.patch) 影响。避免另写色板或强制更换主题。离线检查可用空的 [config] 和 [templates] 两节、隔离的 HOME 与 XDG 目录运行以下命令。索引 0 仅用于可重复测试，实际种子由 DMS 决定。

```sh
matugen --config test.toml --dry-run --source-color-index 0 -t scheme-expressive -j hex image Dawn.png
```
