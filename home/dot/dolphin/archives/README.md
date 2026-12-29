# Dolphin 归档支持

[Dolphin 入口](../default.nix) 已导入 `./archives/archives.nix`。
[归档模块](./archives.nix) 将 `unrar` 加入用户环境，供 Ark 的 `kerfuffle_clirar` 通过
会话 PATH 查找。仅提供 RAR 读取和解压。原有的 [Ark](../packages.nix) 和
[p7zip 的 7z 入口](../../cli-tools/core.nix) 保持不变。

## 中文 ZIP

日常解压继续使用 Ark。旧 ZIP 文件名乱码时，在 Dolphin 中选中单个本地
`.zip`，使用「按 GBK 解压到新目录」。例如 `资料.zip` 的内容会写入同级的
`资料/`。同名文件、目录或链接已存在时操作失败，须先自行选择其他名称。

- 仅支持本地 Btrfs、ext4、XFS、F2FS、tmpfs 和 ZFS。逐级固定路径，拒绝[云盘入口及子目录](../cloud_paths.py)（含掉挂时的解压目标）、链接和未知挂载。
- [解压程序](./extract_gbk.py) 仅对未标记 UTF-8 的文件名使用 GBK，不转码文件内容。
  仅接受未加密的 Store 或 Deflate 条目，最多 10000 项、每条路径最多 64 层。
  拒绝绝对路径、反斜线、点路径、重名、链接、特殊文件和存在歧义的名称。
- 写入前按声明大小预检空间并预留 16 MiB。每次在同级私有临时目录内独立解压，
  逐层拒绝跟随链接，校验完成后用 Linux `renameat2(RENAME_NOREPLACE)` 原子发布。
  文件系统不支持私有目录或该发布方式时停止。不会改写源文件或合并已有目录。
- 失败时只清理本次创建的临时输出。断电或强制终止可能留下 `.extract-gbk-*`。
  手动清理前须确认对应进程已退出，并单独核对目录归属和内容。

## 验证和回退

在本目录运行以下命令。[测试](./test_extract_gbk.py) 仅在 `work/` 内创建小型样本。

```bash
nix-instantiate --parse archives.nix >/dev/null
python3 -B -m unittest -v test_extract_gbk
```

按 [Home Manager 指南](../../README.md) 构建。应用后重新打开 Dolphin 和 Ark，
在同一桌面会话中用 `command -v ark unrar 7z` 和 `ark -m` 检查入口与
`application/vnd.rar`。格式枚举只能验证插件发现。用自建样本对比普通、
分卷及加密 RAR5 的解压内容，从首卷开始，另测缺卷和错误密码提示。
检查 UTF-8 ZIP 和 7z 的默认操作、旧编码 ZIP 菜单及重复解压时的拒绝覆盖提示。

验收 Ark 批量解压时，逐项核对文件名和内容。关闭缺卷错误框或取消密码输入后，
`ark -b` 仍可能以 0 退出。用首项明文、次项加密的 ZIP 检查取消路径，
首项可能已写入。重试时使用新的空目录，保留原包，不自动清理已有文件。

回退时移除该导入并重新应用 Home Manager，或恢复先前的用户世代。
已发布的目录由用户保留，无需切换 NixOS 或重启系统。

## 跨工具掉挂回归

[三个工具共用的路径检查](../cloud_paths.py) 仅匹配主目录下完整的入口名称，仍允许
`~/Local/Documents` 和 `~/Documents-old`。调整 [Drive 入口](../../s3-mount/folders.nix)
时同步核对名单。具备 PyQt6、Poppler 工具和 FFmpeg 时，在 Dolphin 模块目录运行
`QT_QPA_PLATFORM=offscreen python3 -B test_cloud_paths.py -v`，用临时 HOME 检查掉挂时的拒写和本地正例。
