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

首次切换不改主机名、SSH 授权、网络入口或现有服务。OpenClaw 不属于这份配置。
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
4. **全局工具链或 GUI 应用**：需纳入 `hosts/beacon/` 统一声明时，由 `dot` 侧修改并执行 `darwin-rebuild switch --flake ~/.dotfiles#beacon`。

## 验证与首次部署

在工作站上先验证求值：

```bash
nix eval --raw --no-write-lock-file .#darwinConfigurations.beacon.system.drvPath
```

目标 Mac 尚未安装 Nix。安装需要在 Mac 本机以管理员身份完成；安装方式参照
[nix-darwin 的前置要求](https://github.com/nix-darwin/nix-darwin#prerequisites)。
获得 Nix 后，应先将**包含本配置的仓库修订**放到 Mac 的工作目录，检查
`git status --short`，再执行：

```bash
nix build --no-link .#darwinConfigurations.beacon.system
sudo nix run nix-darwin#darwin-rebuild -- switch --flake .#beacon
```

首次切换要在可访问 Mac 本地控制台或已有 SSH 会话保活时执行；切换后核对
`darwin-rebuild --version`、Home Manager 用户包、原有 SSH、OpenClaw 与 Minecraft
的状态。构建成功不能替代这些实机检查。后续更新使用
`sudo darwin-rebuild switch --flake <仓库路径>#beacon`。

若首次切换产生问题，可用 `darwin-rebuild --rollback` 回退到上一个
nix-darwin generation；Nix 安装本身的卸载步骤取决于所选安装器。
