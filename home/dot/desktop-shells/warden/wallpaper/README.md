# Warden 山湖壁纸

原稿来自 [Warden-Live 原始设计包](../../../../../modules/system/desktop/warden-live/README.md#素材来源)的 Dawn、Noon、Sunset、Night 静态矢量稿。桌面版保留山湖轮廓和分色，减弱星光及顶栏、Dock 下方的明暗变化，将正午太阳移到右峰上方，给上方居中的时钟留空。

打开 [离线预览](preview.html) 可在两屏同步选景，点击「跟随本地时间」或重新加载即可回退。占位条和时钟仅用于检查构图。[四景对照](comparison.png) 左列为 16:10，右列为 16:9。按 DMS 的 Fill 居中覆盖，内屏左右各裁约 5%，外屏完整显示。未读取个人布局。

在本目录执行以下命令。生成器只读原稿，覆盖本目录四张 3840×2160 PNG 和对照图，需要 Python 3 和 rsvg-convert。

```sh
python3 render.py
TZ=Asia/Shanghai node --test scene.test.js
TZ=UTC node --test scene.test.js
node scene.js
```

## 供桌面入口接入

当前没有服务或 IPC 写入。将四张 PNG 与 scene.js 放在同一稳定目录，单独存放对照图。仅在用户启用后，于会话就绪、唤醒、时区变更及本地 05、08、17、20 时调用 Node 运行 scene.js。它只输出当前图片的绝对路径，缺图时返回失败。相同路径跳过，失败保留现状。

DMS 2 的 9f39bde 版本中，`Services/WallpaperCyclingService.qml` 提供 `dms ipc call wallpaper get` 和 `set <绝对路径>`。分屏模式使用 `getFor <屏幕名>` 和 `setFor <屏幕名> <绝对路径>`。检查响应中的 `ERROR:`。set 会清空轮播目录，setFor 还可能开启分屏并清空该屏轮播目录。按明暗分别设图时，`Common/SessionData.qml` 会更新对应路径。

建议首版只接入单图且无轮播、无明暗分图的模式，无法确认时跳过。首次切换前保存原路径，手动换图后暂停自动切换。停用时先停止调度，仅当仍显示本功能上次设置的图片且原路径有效时恢复原图。不要使用 clear，它会清除分屏设置。

`Modules/WallpaperBackground.qml` 通过 `Common/Theme.qml` 将 Fill 映射为 PreserveAspectCrop。setWallpaper 保存后请求生成系统主题。动态主题按 matugenTargetMonitor 或首屏选图，Matugen 可用时通过 dms matugen queue 生成，受方案、智能模式、用户模板和 [Warden 色板补丁](../palette.patch) 影响。避免另写色板或强制更换主题。离线检查可用空的 [config] 和 [templates] 两节、隔离的 HOME 与 XDG 目录运行以下命令。索引 0 仅用于可重复测试，实际种子由 DMS 决定。

```sh
matugen --config test.toml --dry-run --source-color-index 0 -t scheme-expressive -j hex image Dawn.png
```
