# 启动器计算与换算

DMS 2 `9f39bde` 的 DLauncherV2 在「全部」模式接受 `=`。已有插件和内置触发词优先，保留 `>`、`;`、文件搜索和 dmenu 的既有行为。若插件占用了 `=`，本适配会让出该前缀。结果使用原生列表、Material 图标和当前主题。回车或单击有效结果时复制，等待、错误和过期条目不复制。历史记录沿用 DMS 的设置。

输入示例为 `=2*(3+4)`、`=2 GiB to MiB`、`=1 in to mm`、`=32 °F to °C`。最多 128 个字符，支持十进制四则运算、括号和一次非负整数乘方（指数最多三位）。转换使用「数值 单位 to 单位」，支持的大小写和量纲见 [QuickCalc.qml](./QuickCalc.qml) 的 `groups`。结果采用 qalc 默认精度。

## 接入

在 [dms-package.nix](../../dms-package.nix) 的 `dms-shell` 第二层中，紧接 `launcher/app-results.patch` 添加以下两条命令。复用 [dms.nix](../../dms.nix) 的 libqalculate，无需导入新模块或更改插件设置。

```nix
apply_ui_patch ${./warden/quick/controller.patch}
substitute ${./warden/quick/QuickCalc.qml} "$ui/Modals/DLauncherV2/QuickCalc.qml" \
  --replace-fail '@qalc@' '${pkgs.libqalculate}/bin/qalc'
```

组件用固定参数直接启动 qalc，清空继承环境并隔离 HOME，不加载货币或数据集。输入变化时取消旧进程，静置 100 ms 后计算，qalc 限时 500 ms，外层 1200 ms 截止。仅接受数值和匹配目标单位的输出。

## 验证与回退

在本目录执行 `bash test.sh`。需要 Quickshell、qalc 和 GNU coreutils。测试在 `work/` 下使用临时 HOME、离屏 Qt 和内存复制回调，以 sleep 模拟慢任务。升级时重新检查 DLauncherV2 的触发词、搜索调度、列表和执行接口。

接入后按仓库流程构建 Home Manager。仅在隔离桌面检查结果列表、切换前缀、关闭重开与复制动作。回退时移除上述接入命令，重新构建、应用 Home Manager 并重载 DMS。
