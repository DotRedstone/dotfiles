# Home Manager：dot 的用户环境

`home/dot/default.nix` 是唯一的用户级 switchboard。每个一级目录或模块负责一个
可独立理解的应用、终端能力或桌面集成；新行为应进入所属模块，不要追加到
`default.nix` 的 `home.packages`。

## 阅读入口

| 要修改的内容 | 入口 |
| --- | --- |
| 桌面会话、窗口、快捷键 | `niri/` |
| 桌面外壳（DMS 2 / Clavis 打包与切换） | [`desktop-shells/README.md`](./desktop-shells/README.md) |
| Noctalia 视觉系统、插件与动态主题（按需使用） | [`noctalia/README.md`](./noctalia/README.md) |
| 输入法和 Rime | [`fcitx5/README.md`](./fcitx5/README.md) |
| Neovim / NixVim | [`nixvim/README.md`](./nixvim/README.md) |
| 浏览器 | `firefox/`、`chrome/`、`zen-browser/` |
| Camoufox 包装和本地配置管理 | [`camoufox/default.nix`](./camoufox/default.nix) |
| 用户级 Mihomo 代理与独立 Chrome | `box-proxy/`、[`docs/box-proxy.md`](../../docs/box-proxy.md) |
| 终端与交互 Shell | `fish/`、`starship/`、`ghostty/`、`zellij/` |
| Agent CLI 与会话管理工具 | [`harness/default.nix`](./harness/default.nix) |
| 开发工具 | `dev/`、`vscode/`、`nixvim/`、`cli-tools/` |
| 应用默认打开方式 | `default-apps/` |
| SOPS 解密后的用户密钥映射 | `secrets/` |

## Agent 工作区

Warden 使用 Herdr Core 和 Herdr Desktop 管理终端会话。Ovis 由 `ovis.service`
随用户会话启动，默认监听 `127.0.0.1:7317`，二进制依赖 Warden 系统层的
`nix-ld`。可用 `systemctl --user status ovis` 和浏览器打开本机地址检查服务。

## 改动规则

- 所有 `.nix` 模块保留标准头部；`default.nix` 只作为 switchboard。
- 应用专属环境变量、桌面条目、补丁和启动包装留在该应用目录，不写入全局模块。
- Noctalia 生成的状态、浏览器 profile、插件 materialization 和密钥解密文件都属于运行时数据，不提交。
- 修改本树后运行：

  ```bash
  home-manager build --flake .#dot@warden
  ```

只有在用户明确要应用变更时再使用 `home-manager switch` 或 `hms`。
