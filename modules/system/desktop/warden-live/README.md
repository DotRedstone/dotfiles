# Warden Live

SDDM 的 Qt 6 登录主题。使用本地时间在 05、08、17 和 20 时切换晨、昼、暮、夜四套山湖与配色。按原稿分离云、水面和流星，动画间保留静止期。登录前不读取用户家目录中的壁纸或 DMS 配色文件。用户头像由 SDDM 提供，无专属头像时使用狐狸。

登录与会话均由 SDDM 提供。会话索引来自原生模型，认证只调用 SDDM 登录接口。电源动作需确认。测试模式下电源能力和登录结果取决于测试后端。不得在测试模式输入真实密码。

## 离线预览与回归

在仓库根目录运行。需要本机已有的 Python 3、PySide6（Qt Quick Controls Basic、Qt SVG、offscreen）和 `rsvg-convert`。优先使用 `PYTHON` 指定的解释器或 PATH 中的 Python，NixOS 上也会查找本地 store。字体与 Qt 版本可能影响字宽和栅格化。

```sh
preview=modules/system/desktop/warden-live/preview/run.sh
"$preview"
# 修改前、修改后分别运行下列两条命令，目录相对 run.sh 所在位置。
"$preview" result-before
"$preview" result-after --before result-before
```

默认输出到 `preview/result-preview/`。同名文件会覆盖，`result-*` 目录由 Git 忽略。
`phases.png` 从上到下为晨、昼、暮、夜，左侧为登录，右侧为启动第 64 帧。
`--before` 额外生成 `comparison.png`，左为基线、右为当前。完整截图和
`report.json` 用于核对尺寸、底栏净距（缩放前）、淡入与进度。检查失败返回非零。

- [模拟数据](preview/Fixture.qml) 直接加载主题，固定日期并使用虚构身份，不连接 SDDM，不提供登录和电源方法。逐小时比对本地时段与启动脚本的 UTC+8 分支，仅读取分支表。
- 串行检查 1280×720、1920×1200、1024×768、720×1080、768×1024。1024×768 和 720×1080 使用长名称及状态文字。检查云、水面、流星的启用条件、循环和时长，截图时冻结动画，夜间取流星最亮处。
- [启动回放](../../boot/warden/preview/splash.py) 将 `warden.script` 的开机绘制部分转为 QJSEngine 可用的语法，模拟图层和通知字宽。每组回放 64 帧，第 12 帧将输入进度从 70% 降到 20%，检查已显示的进度不回退。只验证绘制和帧序，不验证 Plymouth 解释器、真实字体、设备刷新率或开机耗时。

## 系统验证与恢复

系统构建计划可另用 `nixos-rebuild dry-run --flake .#warden --no-write-lock-file` 检查。
在 [sddm.nix](../sddm.nix) 将 `useWardenLive` 设为 `false` 并重新构建，可恢复 SilentSDDM 的 rei 主题。主题不更改 systemd-boot、PAM 或 DMS 锁屏。

## 素材来源

山湖、狐狸和花瓣取自 Warden-Live 原始设计包的静态矢量稿。操作图标来自 MonetCraft Solid 的 Material Symbols Rounded 轮廓，见 [Apache 2.0](Apache-2.0.txt)。NixOS 雪花基于 Simon Frankau 和 Tim Cuthbertson 的 [NixOS artwork](https://github.com/NixOS/nixos-artwork)。Niri 标志使用 MonetCraft 的单色改绘，保留 CC BY-SA 4.0，来源和许可见 [Symbols.tsv](Symbols.tsv)。未引入预览用的账号、头像照片、文字轮廓或系统世代数据。
