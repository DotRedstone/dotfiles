# SSH 终端兼容性

在仓库根目录运行离线自检。使用本机的 Python 3、Nix、OpenSSH、Ghostty、Fish 和 `tput`。

```sh
python3 -I home/dot/ssh/test-terminal.py
```

[自检脚本](./test-terminal.py)在临时 HOME 中读取仓库的 Ghostty 配置，检查 SSH 集成开关、退格与 Delete 的 terminfo 序列，以及 Fish Vi 插入模式的预设键位。
它仅离线求值 [SSH 模块](./default.nix)的 `programs.ssh.extraConfig`，不构建 Home Manager。
`ssh -G` 也会运行 `Match exec`，因此脚本先核对规则，再用 `-F` 指向隔离配置。修改规则时需同步审阅测试中的允许列表。

测试只解析合成主机的客户端选项，模拟直接启动和 Zellij 窗格中的环境，不加载个人 SSH 配置或 Fish 历史，也不发起连接。
`-T` 下仍可能看到 `setenv TERM=…`，此时没有请求 PTY。仅凭 `ssh -G` 无法确认远端收到的值。

## 隔离回环 PTY 验收

在 Warden 上以普通用户运行[回环测试](./test-pty.sh)。需要允许非特权用户命名空间，且 `PATH` 中有 `sway-unwrapped` 提供的 `sway`。将 `./result` 指向当前源码对应的 Home Manager 构建产物，或直接传入该世代的 store 路径，无需激活。

```sh
home/dot/ssh/test-pty.sh ./result
```

脚本只从构建产物的 SSH 配置提取并核对 `Match exec` 和 `SetEnv`。独立命名空间内的 OpenSSH 客户端与服务端通过回环连接，使用临时 HOME、临时密钥和固定的测试主机公钥。隔离失败即退出，不读取个人 SSH 配置、不使用代理。

无头 Sway 下的 `wtype` 向 Ghostty 发送按键。四个入口分别是 Fish、Zellij 锁定窗格中的 Fish、DMS 直连和带端口选项的已保存条目。后两项由 Quickshell 执行[启动器补丁](../desktop-shells/warden/ssh/launcher.patch)中的启动逻辑，使用合成条目，跳过插件界面和历史。中文直接输入 Unicode 字符，不覆盖输入法选词。

四条路径均应从本地 `xterm-ghostty` 回退到远端 PTY 的 `xterm-256color`。测试核对下述退格与 Delete 字节、UTF-8 原始输入，并用 Bash 行编辑将「中x文」改成「中国」。最后一次强制保留 `xterm-ghostty`，此时远端缺少对应 terminfo，预期显示 `xterm-ghostty missing`，随后输出 `PASS`。

## 排查退格与单次覆盖

在出现问题的本地窗格中执行以下只读检查，分别对照 Ghostty 和 Zellij。

```sh
printenv TERM
tput kbs | od -An -tx1
tput kdch1 | od -An -tx1
stty -a
```

对 `xterm-ghostty` 和 `xterm-256color`，退格对应 `7f`，通常与 `erase = ^?` 一致。Delete 对应 `1b 5b 33 7e`。
这些值描述终端能力和当前行规程，应用仍可自行处理按键。Zellij 中先确认处于锁定模式，再检查窗格实际的 `TERM`。是否触发 SSH 回退只取决于该值，不能从 `TERM_PROGRAM` 推断。

保留原终端类型的单次用法见[终端指南](../../../docs/terminal-ghostty.md#保留会话)。
OpenSSH 客户端采用第一条生效的 `SetEnv`。单独指定 `-o "SetEnv=LANG=C"` 也会覆盖配置里的 TERM 回退。
需要同时设置两项时，在同一个选项中写 `-o "SetEnv=LANG=C TERM=xterm-256color"`。下次省略此选项即可恢复默认行为。
