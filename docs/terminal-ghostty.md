# Warden 终端上手指南

按 **Mod+Enter** 打开 Ghostty。在 Fish 的空输入行按 **Alt+A**，输入中文用途或英文命令搜索。
第一次回车把完整命令填到输入行，补齐参数后再按回车执行。按 Esc 取消。已有输入时菜单会保留原文。

## 终端启动

登录图形会话后，`warden-ghostty-prewarm.timer` 按[应用清单](../home/dot/app-prewarm/apps.nix)中的延时让 Niri 启动无窗口的 Ghostty。已有实例时直接复用。按 `Mod+Enter` 创建窗口，关闭最后一个窗口后保留进程，显式退出应用可释放资源。预热和快捷键启动的实例均使用单实例模式，普通命令行调用保留原参数。

在 Ghostty 下，Fish 的 `done` 插件在启动时检查 Niri 套接字和命令是否可用，执行命令时再记录焦点。升级后可用 `systemctl --user status warden-ghostty-prewarm.timer` 检查定时器，用 `busctl --user status com.mitchellh.ghostty` 核对实例，关闭全部窗口后再开窗检查进程是否复用。

## 关闭确认

[应用专属样式](../home/dot/ghostty/dialog.css)由 Home Manager 发布。常规模式下确认框使用高层容器色和 28 像素圆角，取消使用选中容器色，关闭使用危险色。高对比模式保留原生确认框。样式不改变触发确认的条件。

用临时窗口运行 `sleep 60`，分别检查关闭分屏和关闭窗口。用 Tab 核对两个操作的焦点，按 Esc 返回并确认命令仍在运行。仅在临时窗口检查，避免终止实际任务。

## 第一次用，走一遍项目流程

1. 输入 `proj`，选一个项目或 `.dotfiles`。也可以用 `proj 关键词` 预先筛选。
2. 按 `Ctrl+Shift+O` 在右侧打开同目录分屏。左侧用 `nvim .` 编辑，右侧用 `gss` 查看改动。
3. 在右侧输入 `gdt` 查看语法差异。用 `gd` 对照实际文本，尤其留意空白和格式变化。
4. 按 `Ctrl+Alt+←` 回到左侧，按 `Ctrl+Shift+Enter` 放大或恢复当前分屏。
5. 在不再使用的分屏按 `Ctrl+Shift+W` 关闭它。需要以后接续的任务请先看[保留会话](#保留会话)。

## 先读懂提示符

[Starship](../home/dot/starship/starship.toml.template) 使用两行提示符。第一行显示主机标签、目录、Git 分支和命令耗时，第二行显示开发环境与输入标记。

- 主机标签默认显示 `dot•warden`。设置了 `VIRTME_KERNEL` 时，内核名替换 `warden`。
- 目录最多显示六级，常用目录使用图标。分支名超过 12 个字符时会截短，完整分支名和工作区状态可用 `gss` 查看。
- 第二行用主色标出 direnv 和 Python 虚拟环境。名为 `.venv` 的环境显示其父目录名，其他环境保留原名。切换工作目录不会改变已激活环境的标签。
- Node.js、Rust、Go 和 C 的版本使用较淡的底色和常规字重。上一条命令失败时，输入箭头前会出现红色叉号。
- 计时胶囊按实际耗时变色。不到 10 秒沿用粉色，10 秒起为梅子色，满 1 分钟使用终端的黄色强调色。成功与失败仍看第二行的输入标记。
- Fish 使用 Vi 键位。`jk` 或 Esc 返回普通模式，`i` 回到插入模式。

## MD3E 圆角标签

Starship、Lazygit、Zellij、btop、Yazi 和 Wiremix 采用与 [NixVim 标签栏](../home/dot/nixvim/bars.nix) 相同的圆端帽。需要能显示 ``、`` 的字体。颜色随 DMS 的明暗方案和壁纸变化。

| 位置 | 看什么 |
| --- | --- |
| Starship | 主机、目录、分支和耗时各用独立胶囊。进入虚拟环境或检测到项目清单时，主机标签切换为第三色 |
| [Lazygit](../home/dot/cli-tools/lazygit-config.yml.template) | 主色标出焦点面板的当前标签和选中行。点标签切换，窄面板先收紧内边距，再仅保留当前标签，可用 `[` 和 `]` 切换 |
| Fish 的 `Alt+A`、`proj`、`np` | fzf 圆角框内的标签标明当前搜索范围，颜色取自终端 ANSI 色板 |
| [Zellij](../home/dot/zellij/config.kdl.template) | 紧凑栏和标签栏用主色标出当前标签，悬停使用辅助色。分屏保留原生圆角边框，`LOCKED` 表示按键交给当前程序 |
| btop | 带编号的面板标题用主色，菜单和次级按钮用中性色。窄面板收起放不下的按钮，仍可用键盘操作 |
| [Yazi](../home/dot/yazi/tabs.lua) | 多标签时每个目录独立显示，点击可切换。当前标签、光标行与普通模式指示使用同一主色容器。窄窗口先缩短目录名，再只显示编号，空间不足时恢复原生标签 |
| [Wiremix](../home/dot/cli-tools/wiremix.toml.template) | 底部当前分类使用圆端帽。下拉菜单和帮助用圆角框，音量过载用错误色 |
| Lazydocker / isd | Lazydocker 用圆角面板和主色边框，isd 按明暗模式选择终端 ANSI 主题 |

Warden 默认深色终端的背景已占用 `surface_container_high`。普通标签用 `surface_container_highest` 与背景区分，用 `primary_container` 和 `on_primary_container` 标出焦点。Lazygit 将色板写入当前明暗模式的主题层，优先于 Snacks 追加的 `gui.theme`。

[Starship 补丁](../home/dot/starship/duration.patch)在达到阈值的样式中选取时间最长的一档。阈值以毫秒为单位，修改[计时分档](../home/dot/starship/duration.toml)后重新构建并应用 Home Manager，再生成 DMS 主题。新开的 Fish 默认读取 `~/.cache/warden-starship.toml`，保留显式设置的 `STARSHIP_CONFIG`。旧窗口继续使用基础配置。回退时取消 [Starship 模块](../home/dot/starship/default.nix)中的包覆盖、附加模板和环境变量设置，重新应用并新开终端。

[Lazygit 的局部补丁](../home/dot/cli-tools/lazygit/pills.go)让标题绘制和鼠标点选共用列宽。设置 `NO_COLOR=1`、缺少必要颜色或出现边缘方向提示时沿用原生标题。升级 Lazygit 时检查 [Home Manager 包覆盖](../home/dot/cli-tools/modern.nix)中的两处源码匹配和[标题测试](../home/dot/cli-tools/lazygit/pills_test.go)。移除该包覆盖即可恢复上游标题，配色仍可单独使用。

[Zellij 补丁](../home/dot/zellij/rounded-ribbons.patch)调整服务端绘制的标签，两端各占一列。`rounded_corners` 只控制窗格边框。上游包和补丁包的版本号相同，已有会话继续使用原来的服务端。字体缺少端帽时可以用 `simplified_ui true` 关闭这组装饰。

要单独验证标签形状，在仓库根目录用 Fish 启动一个新会话。以下命令沿用当前配色和键位，无需切换 Home Manager。

```fish
set -l zj (nix build --no-link --print-out-paths --no-write-lock-file '.#homeConfigurations."dot@warden".config.programs.zellij.package')
and "$zj/bin/zellij" --session "preview-$fish_pid"
```

先确认紧凑栏的单个标签两侧都是圆弧，再检查多标签下的中文点选。应用新版 DMS 模板后，在新会话中另测 `Ctrl+G` 解锁。

[btop 补丁](../home/dot/cli-tools/btop/rounded-titles.patch)复用 DMS 生成的 `noctalia` 主题。使用时选择该主题并打开 `rounded_corners`。切到其他主题、关闭圆角或进入 TTY 模式均沿用上游标题。换色后重新打开 btop，检查窄窗口里的网络按钮和进程计数。

这两项包覆盖需要在升级时重新编译并检查补丁。单独回退时，移除 [Zellij 的包覆盖导入](../home/dot/zellij/default.nix)或将 [btop 的包覆盖](../home/dot/cli-tools/modern.nix)换回 `btop`，重新构建并应用 Home Manager。两者的主题仍可独立使用。

## 常用操作

| 用途 | 输入或按键 | 行为 |
| --- | --- | --- |
| 找命令 | `Alt+A` / `abbr --show` | 前者搜索常用操作，后者列出全部缩写 |
| 浏览文件 | `y` | 打开 Yazi，退出时切换到选中目录 |
| 进入项目 | `proj` / `croot` | 前者只列出 `~/Projects` 的一级目录和 `~/.dotfiles`，后者回到当前 Git 工作树根目录 |
| 精确路径 / 最近目录 | `cd` / `z` / `zi` | 分别用于精确切换、模糊跳转、交互选择 |
| 插入路径 | `Ctrl+T` | 用 bat 预览普通文件，用 eza 预览目录，选中后填入命令行 |
| 切换子目录 | `Alt+C` | 用 eza 预览目录，选中后进入 |
| 搜索历史 | `Ctrl+R` | 沿用 Fish 和 fzf 的本地历史搜索 |
| 看磁盘 | `duf` / `dust -d 1 .` | 查看文件系统容量或当前目录下一层的占用。大目录扫描可能较慢 |
| 查看 Git 改动 | `gss` / `gd` / `gds` | 简短状态、工作区差异、暂存区差异 |
| 按语法审查 | `gdt` / `gdts` | 仅本次 Git diff 使用 Difftastic。原生 Git、Lazygit 和脚本不受影响 |
| 分块暂存 | `gap` / `lazygit` | 多个会话共享仓库时先核对文件和改动块 |

[列表命令](../home/dot/cli-tools/modern.nix) 统一使用 eza。`ll` 是长列表，`la` 和 `lla` 还显示隐藏文件，`lt` 显示目录树。
需要系统版时用 `command ls`。原来的 `cat`、`grep`、`find`、`curl`、`df`、`cd` 保持标准参数语义。
按需直接输入 `bat`、`rg`、`fd`、`xh`、`duf` 和 `dust`。

## 文件与诊断

在 Yazi 中依次按 `g d` 到 `~/.dotfiles`，`g p` 到 `~/Projects`，`g D` 到 `~/Downloads`。
用 `t t` 在当前目录新开标签，按 `1` 到 `9` 直达，或用 `[` 和 `]` 切换。`Ctrl+C` 关闭当前标签，关掉最后一个时退出。

以下[交互工具](../home/dot/cli-tools/interactive.nix)可从空行按 `Alt+A` 搜索。选中只填入命令，按需补上路径，再回车执行。输入文件名时也可用 `Ctrl+T` 选择。

| 想做什么 | 命令示例 | 使用提示 |
| --- | --- | --- |
| 找出哪个子目录占空间 | `dua interactive .` | 从项目目录开始。标记后可以删除文件，清理前核对路径 |
| 折叠浏览 JSON | `jless package.json` | 也可用管道输入，如 `nix flake metadata --json \| jless` |
| 对照日志 | `lnav app.log worker.log` | 指定要查看的文件，避免无参数时自动查找系统日志 |
| 追踪 Nix 依赖 | `nix-tree /run/current-system` | 也可指定单个 Nix store 路径，查看谁引入了某个包 |
| 查服务状态和日志 | `isd` | 主题生成后默认打开用户服务，执行重启等操作前核对作用域 |
| 查容器和镜像 | `lazydocker` | 需要可用的 Docker 守护进程。保留 Warden 的按需启动设置 |
| 调音量和输出设备 | `wiremix` | 用 `wiremix -v output` 直接进入输出设备，原有 `pulsemixer` 仍可用 |

## Nix 开发

| 问题 | 示例 |
| --- | --- |
| 包或选项叫什么 | `np ghostty`，用方向键预览，回车输出所选条目，Esc 取消 |
| 需要普通的文本搜索 | `ns ripgrep` 展开为 `nix search nixpkgs ripgrep` |
| 哪个包提供某个文件 | 准备文件索引后运行 `nix-locate 'bin/hello'` |
| 临时试用软件 | 在 `Alt+A` 中选“临时使用包”，在 `nixpkgs#` 后补包名 |
| 进入开发环境后继续用 Fish | 输入 `nd` 再按空格，光标停在目标位置。填入 `.#flutter` 后得到 `nix develop .#flutter --command fish` |

`nd` 留空目标时使用当前 Flake 的默认开发环境。保留原始 `nix develop` 和 `nix-shell`，可显式选择其他命令。
Fish 仅在未设置时提供 `NH_FLAKE` 和 `NH_ROM` 的默认值，`nh search` 沿用自身的频道选择。
`nrs`、`nrb`、`hms` 指向主仓库 `~/.dotfiles`，不会自动部署当前工作树。服务器命令的第一个参数补全主机名，
随后可补 `--switch`。默认 `test` 也会激活远端配置，操作前阅读[日常维护](./maintenance.md#远程主机)。

**两套索引分别维护。** [nix-search-tv](https://github.com/3timeslazy/nix-search-tv) 首次查询需要联网准备 Nixpkgs、NixOS、Home Manager 和 Darwin 索引。
搜索结果用于发现候选项，实际可用性以仓库锁定的输入和目标平台为准。
[nix-locate](https://github.com/NixOS/nix-index) 依赖单独的文件数据库。首次使用前可手动运行 `nix-index`，这会下载大量元数据并使用本地磁盘。
Shell 启动和输错命令时均不会触发建库。

## 窗口与分屏

| 操作 | 快捷键 |
| --- | --- |
| 新窗口，从主目录开始 | `Mod+Enter` 或 `Ctrl+Shift+N` |
| 新标签，延续当前目录 | `Ctrl+Shift+T` |
| 标签概览 / 下一个 / 上一个 | `Ctrl+Shift+G` / `Ctrl+Tab` / `Ctrl+Shift+Tab` |
| 向右 / 向下分屏 | `Ctrl+Shift+O` / `Ctrl+Shift+E` |
| 切换分屏 / 放大与恢复 | `Ctrl+Alt+方向键` / `Ctrl+Shift+Enter` |
| 关闭当前分屏，最后一个分屏关闭时结束该标签 | `Ctrl+Shift+W` |
| 复制 / 粘贴 | `Ctrl+Shift+C` / `Ctrl+Shift+V` |
| Ghostty 命令面板 / 重载配置 | `Ctrl+Shift+P` / `Ctrl+Shift+,` |

**选中只更新主选区**，可用中键粘贴。要把内容放进系统剪贴板，请显式复制。
终端程序接管鼠标时可按住 Shift 拖选。`Ctrl+Enter` 留给终端内的应用。
目录继承依赖 Shell 的目录上报，仅延续可用的本地路径。新分屏不会复制 SSH 连接、进程或临时环境变量。

## 保留会话

日常分屏用 Ghostty。需要关闭窗口后继续运行时，先在项目目录中输入 `zs demo`，
展开为 `zellij attach --create demo`。再次输入同一个名字即可接入。`zl` 列出会话，`za demo` 只请求接入。
沿用的布局可用 `zn vibe`、`zn blog`、`zn java-test` 启动，先检查[布局里的启动命令](../home/dot/zellij/layouts/)。

[Zellij](../home/dot/zellij/config.kdl.template) 使用 `unlock-first`，默认将 `Ctrl+R`、`Ctrl+T` 交给 Shell。
以下按键依次输入，每次以 `Ctrl+G` 解锁开始。

| 后续按键 | 功能 |
| --- | --- |
| `p` → `r` 或 `d` | 在会话内向右或向下分屏 |
| `p` → `f` | 放大或恢复会话内的分屏 |
| `t` → `n` | 新建会话内标签 |
| `o` → `d` | 分离并保留会话 |
| 再按 `Ctrl+G` | 从普通管理模式重新锁定 |

**远端任务需要在远端启动复用器。** 在已安装 Zellij 的服务器上运行 `zellij attach --create demo`，
分离后再断开 SSH。本地会话无法保证断网后远端进程继续运行。会话也不保证跨重启恢复进程。

[OpenSSH 配置](../home/dot/ssh/default.nix) 仅在本地 `TERM=xterm-ghostty` 时向远端声明 `xterm-256color`。
已确认远端有对应 terminfo 时，可用 `ssh -o "SetEnv=TERM=$TERM" host` 单次保留原类型。
命令行的首个 `SetEnv` 会覆盖整组设置，需要的变量应一并列出。参见 [SSH 终端兼容性](../home/dot/ssh/README.md)。远端的 Shell、快捷键和提示符由远端配置决定。

## 远程文件传输

在本地 Fish 使用 [远程文件命令](../home/dot/fish/transfer.nix)。按 `Alt+A` 搜索“远程”，也可在命令后按 Tab 补全主机。下表的 `sample` 代表 SSH 别名。

| 命令 | 操作 |
| --- | --- |
| `yr` | 选择主机，Esc 取消。Yazi 的 `1` 是本地，`2` 是远程。在来源按 `y`，切换标签后按 `p` 复制 |
| `yr sample /srv/data` | 直接打开指定的远程目录，省略目录时从远程家目录开始 |
| `yr --gui` | 选择主机，用 Dolphin 双栏浏览本地目录和 SFTP 地址 |
| `send ./report.pdf` | 选择主机，上传到远程家目录 |
| `send sample ./results incoming` | 上传整个目录到远端的 `incoming/`。将源改成 `./results/` 则只传目录内容 |
| `pull sample results/report.pdf` | 下载到本地当前目录，可在末尾追加本地目标目录。只给源路径时选择主机 |

`send` 和 `pull` 需要两端都有支持 `-s` 的 rsync。默认跳过同名文件，不删除目标端多余文件。将 `--dry-run` 放在主机名前可预览，`--replace` 允许更新同名文件。中断后重跑同一命令可复用目标端 `.rsync-partial/` 中的数据。相对远程路径从家目录开始，含空格的路径加引号。

`yr` 用 OpenSSH 和 [临时 SSHFS 目录](../pkgs/warden-remote/browse.sh) 访问远端，SSH 标签内的编辑、移动和删除直接作用于远程文件。待复制完成后退出 Yazi，程序会卸载并清理临时目录。若提示目录占用，关闭占用程序后按提示卸载。当前会话不支持 FUSE 时可用 `yr --gui` 或 `sftp sample`。Dolphin 使用 KIO，遇到无法解析的 SSH 别名时可用 `Ctrl+L` 输入 `sftp://用户@主机:端口/`。

## 旧缩写迁移

| 原缩写 | 新缩写 | 作用 |
| --- | --- | --- |
| `gundo` | `git-uncommit` | 将 HEAD 软重置到上一提交，保留索引和工作区 |
| `hme` | `hm-expire-old` | 清理旧的 Home Manager 世代 |
| `zka` | `z-kill-all` | 终止所有 Zellij 会话 |
| `zda` | `z-delete-all` | 删除 Zellij 会话记录 |
| `bsd` | `btrfs-delete-tree` | 递归删除指定的 Btrfs 子卷 |
| `ds` | `dust` | 查看目录占用 |

## 生效、验证与回退

- [Fish 缩写与补全](../home/dot/fish/config.nix)、[交互工具](../home/dot/fish/tools.nix)、[软件包与 fzf](../home/dot/cli-tools/modern.nix) 及 [Ghostty 的 Fish 集成](../home/dot/ghostty/default.nix) 由 Home Manager 管理。合入主仓库后先用 `home-manager build --flake .#dot@warden` 验证，应用后新开终端。检查 `type ls`、`abbr --show`、`bind -M insert alt-a` 和 `proj` 取消行为。
- [默认应用模块](../home/dot/default-apps/default.nix) 设置 `TERMINAL=ghostty` 和 xdg-terminal-exec。DMS 终端选项保留自动，文件夹默认交给 Dolphin。
- [Ghostty 配置](../home/dot/ghostty/config) 由 `~/.config/ghostty/config` 链接到主仓库。合入后即使尚未切换 Home Manager，重载也可能读到新配置。用 `ghostty +validate-config` 验证，切换目录后实测新窗口、标签和分屏。字体依次为 Maple Mono NF、FZYJHK B、Symbols Nerd Font Mono。触控板使用像素滚动，滚轮每格三行。
- [DMS 模板](../home/dot/desktop-shells/dms-templates.nix) 生成 Ghostty 的 Noctalia 主题，重载时依次读取 GTK 4 配色和[弹窗样式](../home/dot/ghostty/dialog.css)。明暗切换时检查重载提示、关闭图标和关闭确认框，按 Esc 取消。不要手改生成文件。
- [Matugen 用户模板](../home/dot/desktop-shells/user-templates.toml) 从主仓库生成 Starship、Lazygit 和 Zellij 配置。触发 DMS 重新生成主题，检查新提示符，分别从 Fish 和 NixVim 重新打开 Lazygit，核对两侧焦点颜色和标签点选。运行 `zellij setup --check` 并检查新会话键位。已有会话先分离，保留任务。
- DMS 启动前将 [Yazi 样式](../home/dot/yazi/md3e.toml.template)合入社区模板，保留文件类型和 MonetCraft 图标规则。更新后让 DMS 重新启动并生成主题，再打开 Yazi 检查中文目录名和标签点选。仅需恢复原生标签时移除 Yazi 的 `initLua` 引用。Wiremix、Lazydocker 和 isd 的配置链接到 Matugen 生成的 `~/.cache/warden-*` 文件，换色后重新打开工具。
- 回退时恢复相应模块和主仓库中的配置、模板，再应用原 Home Manager 世代，重新生成主题并重载 Ghostty。仅切换世代无法还原主仓库直链和已生成的主题文件。无需重启系统。
