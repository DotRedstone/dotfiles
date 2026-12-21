# Home Manager：dot 的用户环境

`home/dot/default.nix` 是唯一的用户级 switchboard。每个一级目录或模块负责一个
可独立理解的应用、终端能力或桌面集成；新行为应进入所属模块，不要追加到
`default.nix` 的 `home.packages`。

## 阅读入口

| 要修改的内容 | 入口 |
| --- | --- |
| 桌面会话、窗口、快捷键 | `niri/` |
| 桌面外壳与动态取色（DMS 2） | [`desktop-shells/README.md`](./desktop-shells/README.md) |
| 输入法和 Rime | [`fcitx5/README.md`](./fcitx5/README.md) |
| Neovim / NixVim | [`nixvim/README.md`](./nixvim/README.md) |
| 浏览器 | `chrome/`、`zen-browser/` |
| Camoufox 包装和本地配置管理 | [`camoufox/default.nix`](./camoufox/default.nix) |
| 用户级 Mihomo 代理与独立 Chrome | `box-proxy/`、[`docs/box-proxy.md`](../../docs/box-proxy.md) |
| 终端与交互 Shell | `fish/`、`starship/`、`ghostty/`、`zellij/` |
| Agent CLI 与会话管理工具 | [`harness/default.nix`](./harness/default.nix) |
| 开发工具 | `dev/`、`vscode/`、`nixvim/`、`cli-tools/` |
| 应用默认打开方式 | `default-apps/` |
| SOPS 解密后的用户密钥映射 | `secrets/` |

## 按项目使用的开发工具

在项目目录执行 `nix develop ~/.dotfiles#flutter` 加载 Flutter 和 `FLUTTER_ROOT`，
或执行 `nix develop ~/.dotfiles#kernel-vm` 加载 QEMU、virtme-ng 和 virtiofsd。
退出子 Shell 后恢复原环境。Warden 的系统环境仍提供 QEMU，用户环境不再重复安装。
定义见 [dev/project-shells.nix](./dev/project-shells.nix)。

`security/` 保留为未导入的独立配置。Android Studio 未在用户环境安装，平台 SDK 和系统级 Android 工具独立管理。

## Agent 工作区

Warden 使用 Herdr Core 和 Herdr Desktop 管理终端会话。Ovis 由 `ovis.service`
随用户会话启动，默认监听 `127.0.0.1:7317`，二进制依赖 Warden 系统层的
`nix-ld`。可用 `systemctl --user status ovis` 和浏览器打开本机地址检查服务。

## 改动规则

- 所有 `.nix` 模块保留标准头部；`default.nix` 只作为 switchboard。
- 应用专属环境变量、桌面条目、补丁和启动包装留在该应用目录，不写入全局模块。
- DMS 生成的状态、浏览器 profile、插件 materialization 和密钥解密文件都属于运行时数据，不提交。
- 修改本树后运行：

  ```bash
  home-manager build --flake .#dot@warden
  ```

只有在用户明确要应用变更时再使用 `home-manager switch` 或 `hms`。
