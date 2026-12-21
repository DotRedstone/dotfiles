# Beacon（Mac mini）配置

本目录是根 Flake 的 `darwinConfigurations.beacon`，面向 Apple Silicon Mac mini
上的现有 `dot` 用户。配置使用 `nix-darwin` 和 Home Manager；`beacon` 是 Flake
输出名，不要求修改 macOS 当前主机名。

## 当前接管范围

| 文件 | 职责 |
| --- | --- |
| `default.nix` | 平台、现有用户和 Nix 基础设置 |
| `headless.nix` | 保持系统不休眠与断电恢复后自动启动 |
| `home.nix` | 组装 `dot` 用户的共享环境与个人 Agent 工作区，不接管现有 Git 或 Zsh 配置 |
| `home-common.nix` | 为 `dot` 与 `dawn` 共享命令行工具与开发语言环境 |
| `development.nix` | Python、Node.js、Go、Rust、Java 21、C/C++ 工具链与 direnv |
| `agent-workspace.nix` | Herdr Core、固定版本 Ovis 用户服务与 Claude Code CLI |
| `agents.nix` | 通过 Homebrew 安装 Codex、OpenCode、Pi、Cursor CLI、Antigravity 与 Skillshare |
| `remote-desktop.nix` | 通过 Homebrew 安装共享桌面应用并启用 macOS 屏幕共享 (VNC) |
| `services/` | 保存待迁移的 Minecraft 与 Ollama 模块，默认均关闭 |

本模块不设置静态 IP，也不管理 SSH 授权。Warden 的 `ssh beacon` 目标由
[加密地址清单](../../docs/secrets-sops.md) 中的 `vps/beacon` 提供。局域网地址由 DHCP
分配时，建议在路由器保留租约。地址变化后先确认主机身份，再更新加密值并切换
Warden 的 Home Manager，用 `ssh -G beacon` 和实际连接分别核对配置与目标。
OpenClaw 不属于这份配置。
Ovis 默认只监听 `127.0.0.1:7317`；手机访问需另行配置可信的 HTTPS
通道和设备配对，不直接开放该端口。Herdr Core 的终端运行时由 `hc` 按需启动，
Ovis 的 LaunchAgent 在用户登录时启动，不接管已有终端。Google Chrome 由
Homebrew cask 装入 `/Applications/` 供多用户共享（各用户登录态与数据隔离）；
首次切换前须在 Mac 安装 Homebrew。macOS 原生屏幕共享 (VNC) 允许本地用户
在 `com.apple.access_screensharing` 授权下建立独立并发图形会话。
Ovis 使用固定版本的服务端和前端发布资产，通过 Nix 管理更新；不要再运行
Ovis 的一键安装器，以免另建一份服务。切换后先用 `hc server status`、
`launchctl print user/$(id -u)/sh.ovis.server` 和
`curl -fsS http://127.0.0.1:7317/api/health` 检查本机服务，并用
`netstat -an | grep '\.5900'` 核对屏幕共享监听状态。
`services/` 中的模块沿用早期草案；启用前需盘点实际数据目录、启动方式、端口与
访问范围，并分别验证。特别是现有 AI 模块的 `dsh-run` 只是环境包装脚本，不能
视作 DSH 已安装。

## 项目开发环境

全局工具链用于临时任务；项目需要特定编译器版本或原生库时，在项目自己的
`devShell` 中声明。Python 项目用 `uv` 管版本、依赖锁和 `.venv`，`direnv` 加载
项目环境；现有 Conda 环境保留，逐项目验证后迁移。

Rust 通过 `rustup` 按用户管理。首次使用先运行 `rustup toolchain list`。未配置默认工具链时，
在对应用户下执行 `rustup toolchain install stable --profile minimal --no-self-update`
和 `rustup default stable`，再用 `rustc -V`、`cargo -V` 核验。项目已有版本约束时按项目选择。

系统默认使用 Apple Clang。EDK2 的 CLANGPDB 构建可使用
`~/.local/share/edk2-llvm/bin/` 下的 Clang、LLVM 和 LLD。仅在对应项目中引用此目录，
避免将它加入全局 `PATH` 后遮蔽 Xcode 工具链。

现机已有 `.zshrc`，Home Manager 暂不改它。首次部署后，将以下 hook 手动合并到
现有 `.zshrc` 末尾并重新打开 shell，之后每个项目的 `.envrc` 仍需单独执行
`direnv allow`：

```zsh
eval "$(direnv hook zsh)"
```

Python 项目可先执行 `uv sync`，平时用 `uv run` 运行命令。如果还需要进入目录时
自动找到 `.venv` 中的命令，可在项目的 `.envrc` 中写 `PATH_add .venv/bin`；
有 Nix `devShell` 的项目再加 `use flake`。Conda 特有的非 Python 原生包应在
相应项目的 `devShell` 中明确声明，不直接把现有 Conda 环境删除。

### `dawn`（标准用户）补充环境边界

`dawn` 通过 `home-common.nix` 共享基础命令行与 `development.nix` 工具链，但不具备管理员权限，也无法写 `/opt/homebrew` 或运行 `darwin-rebuild`。在 `dawn` 下补环境应按以下顺序处理（专门的 Agent 挂载目录与提示词位于 Mac 的 `/Users/dawn/env/`）：

1. **Python / Node 等语言依赖**：在项目目录内使用 `uv`（`uv venv`、`uv pip install`、`uv python install`）或项目局部包管理器解决，不修改只读的全局 `python3`。
2. **临时或项目级原生工具**：使用 `nix shell nixpkgs#<pkg>` 或项目自己的 `flake.nix`（`nix develop` / `direnv`）。
3. **用户级常用 CLI**：使用 `nix profile install nixpkgs#<pkg>` 安装到 `dawn` 自己的 `~/.nix-profile`。
4. **全局工具链或 GUI 应用**：需纳入 `hosts/beacon/` 统一声明时，由 `dot` 侧修改并按下节验证、切换。

## 验证与更新

在工作站上先验证求值。

```bash
nix eval --raw --no-write-lock-file .#darwinConfigurations.beacon.system.drvPath
```

Mac 已使用 Determinate Nix，保留 `nix.enable = false`，由 nix-darwin 管理系统配置。
在 Mac 的仓库根目录确认修订和未提交改动，构建后比较目标路径与当前系统。

```bash
git status --short
git rev-parse HEAD
nix build --no-write-lock-file --no-link --print-out-paths .#darwinConfigurations.beacon.system
readlink /run/current-system
```

确认目标版本后，保留本地控制台或现有 SSH 会话，执行
`sudo darwin-rebuild switch --flake .#beacon`。切换后重新核对系统路径、SSH 新连接、
用户工具链和上文列出的服务。Minecraft 与 OpenClaw 需按各自的启动方式另行核验。

需要回退时用 `darwin-rebuild --list-generations` 查找原世代，再执行
`sudo darwin-rebuild --switch-generation <世代号>`。用户自行安装的 Rust 工具链与
Homebrew 状态需单独核对。
