# Chrome 动态主题

DMS 或 Noctalia 渲染 `colors.json.template` 后，会调用 `chrome-theme-injector`。
脚本从 `~/.cache/chrome-noctalia-theme/colors.json` 读取强调色与窗口背景，
优先更新 Google Chrome 的默认配置，找不到时使用 Chromium 的默认配置。
写入原生配色时会清除旧的扩展主题选择。

默认保留运行中的浏览器。即使 `SingletonLock` 是悬空链接，也按正在使用处理。
如果换色时浏览器开着，可以完全退出后运行 `chrome-theme-injector`，再打开浏览器。
脚本先在同目录写入临时文件，替换 Preferences 前再次检查锁。

`CHROME_THEME_RESTART=1` 仅尝试重启显式传入对应 `--user-data-dir` 的浏览器。
未匹配到目标进程或未等到锁释放时会放弃写入。
