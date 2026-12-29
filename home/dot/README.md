# Home Manager：dot 的用户环境

`home/dot/default.nix` 是唯一的用户级 switchboard。每个一级目录或模块负责一个
可独立理解的应用、终端能力或桌面集成；新行为应进入所属模块，不要追加到
`default.nix` 的 `home.packages`。

## 阅读入口

| 要修改的内容 | 入口 |
| --- | --- |
| 桌面会话、窗口、快捷键 | `niri/` |
| 登录预热、待命与延时 | [应用预热清单](./app-prewarm/apps.nix) · [接入与验证](./app-prewarm/README.md) |
| 桌面外壳与动态取色（DMS 2） | [`desktop-shells/README.md`](./desktop-shells/README.md) |
| 输入法和 Rime | [`fcitx5/README.md`](./fcitx5/README.md) |
| Neovim / NixVim | [`nixvim/README.md`](./nixvim/README.md) |
| Google Drive 挂载、同步和备份 | [`s3-mount/README.md`](./s3-mount/README.md) |
| 浏览器 | `chrome/`、`zen-browser/` |
| Camoufox 包装和本地配置管理 | [`camoufox/default.nix`](./camoufox/default.nix) |
| 用户级 Mihomo 代理与独立 Chrome | `box-proxy/`、[`docs/box-proxy.md`](../../docs/box-proxy.md) |
| 终端与交互 Shell | `fish/`、`starship/`、`ghostty/`、`zellij/` |
| Agent CLI 与会话管理工具 | [`harness/default.nix`](./harness/default.nix) |
| Antigravity 账号管理与配额 | [`antigravity-manager/`](./antigravity-manager/) |
| 开发工具 | `dev/`、`vscode/`、`nixvim/`、`cli-tools/` |
| 游戏与启动器 | `steam/`、`axolotl/`、[`bedrock-on-linux/`](./bedrock-on-linux/default.nix) |
| 应用默认打开方式 | `default-apps/` |
| SOPS 解密后的用户密钥映射 | `secrets/` |

## Antigravity 账号管理

桌面入口为 Antigravity Manager（`am-gui`），命令行使用 `am`，Google 官方 CLI 仍为 `agy`。
更新时选择上游 `am-v*` 标签。Manager 不提供原 Tools 的 AI 反代网关。
两版共用 `~/.antigravity_tools/`。回退时先退出 Manager，恢复原 Home Manager 世代，
再启动 Tools。配置世代不包含账号数据，切换版本前应单独备份该目录。

## 按项目使用的开发工具

在项目目录执行 `nix develop ~/.dotfiles#flutter` 加载 Flutter 和 `FLUTTER_ROOT`，
或执行 `nix develop ~/.dotfiles#kernel-vm` 加载 QEMU、virtme-ng 和 virtiofsd。
退出子 Shell 后恢复原环境。Warden 的系统环境仍提供 QEMU，用户环境不再重复安装。
定义见 [dev/project-shells.nix](./dev/project-shells.nix)。

`security/` 保留为未导入的独立配置。Android Studio 未在用户环境安装，平台 SDK 和系统级 Android 工具独立管理。

## Agent 工作区

Warden 的 Orca IDE 由 [`harness/orca.nix`](./harness/orca.nix) 与 [`harness/orca-package.nix`](./harness/orca-package.nix) 基于官方 AppImage 封装管理，升级时同步上游 `latest-linux.yml` 中的 `version` 与 `sha512`。

## 改动规则

- 所有 `.nix` 模块保留标准头部；`default.nix` 只作为 switchboard。
- 应用专属环境变量、桌面条目、补丁和启动包装留在该应用目录，不写入全局模块。
- DMS 生成的状态、浏览器 profile、插件 materialization 和密钥解密文件都属于运行时数据，不提交。
- 修改本树后运行：

  ```bash
  home-manager build --flake .#dot@warden
  ```

只有在用户明确要应用变更时再使用 `home-manager switch` 或 `hms`。

### 微信文件选择器

微信内置 Qt 通过 [微信启动脚本](./wechat/package.nix) 指定 `xdgdesktopportal`。重启微信后，从聊天工具栏打开文件并取消，核对 KDE 选择器的明暗配色和多选。仅设置 `QT_USE_PORTAL` 仍可能回退到内置对话框。

### Zen 界面配色

[默认应用模块](./default-apps/default.nix) 以 `zen-beta.desktop` 作为唯一可见的 Zen Browser 入口，保留上游的窗口关联和桌面动作。`zen.desktop` 只用于兼容按名称启动的程序。

[MD3 Color Sync](./zen-browser/live-theme/) 通过 Zen 的轻量主题接口更新窗口。仅允许该扩展连接本机色板读取程序。程序每两秒检查一次 DMS 色板的文件状态，内容改变后仅发送校验过的界面色值和明暗模式。浏览器界面和网站样式分别更新，网页正文不会传给本地程序。

初次部署或升级扩展后完全退出并重新打开 Zen。更换壁纸时，在同一窗口检查标签选中背景、侧栏和地址栏。若未更新，检查扩展启用状态、`zen.theme.disable-lightweight` 是否为 `false`，以及 `~/.mozilla/native-messaging-hosts/org.md3.zen_palette.json` 是否可用。停用扩展并重启可恢复启动时读取的 Matugen 色板。

Home Manager 激活和 Matugen 换色后，`zen-sync-content` 将色板与网页规则原子合并到 `~/.cache/noctalia/zen-browser/md3-content.css`，由 Zen 的 `userContent.css` 引用。Dark Reader 动态深色模式下按网页原始灰度映射近白背景，保留彩色元素。默认在启动时读取普通网页色板。可在 MD3 Color Sync 选项中开启「Dark Reader 全站实时取色」，授权访问 HTTP 和 HTTPS 网站后，扩展向普通顶层页面注入颜色变量，仅在 Dark Reader 动态深色模式下生效。排除名单按域名及其子域匹配，只停止实时同步，仍保留启动时色板。关闭全站开关会撤回实时样式并申请移除全站权限。四个独立站点仍由各自开关管理。排查时确认链接目标存在，并检查网页根节点的 Dark Reader 标记。

在 `about:addons` 的 MD3 Color Sync 选项中管理[网站配色](./zen-browser/live-theme/sites.js)。Gemini 默认启用，ChatGPT、GitHub 和 YouTube 按站申请授权。扩展只向匹配的顶层页面注入 CSS，桌面切到浅色或关闭开关后撤回样式。站点需使用自己的深色主题，其他页面继续由原有样式和 Dark Reader 管理。若站点改版后背景失效，先检查根节点的深色标记，再检查对应容器。Gemini 的侧栏和聊天区使用不同的主题变量，升级时还需核对网站公开的 Islands 样式表，分别验证正文、消息卡片、底部输入区和首页模式栏。首页输入区仅通过主题变量取色，保持外层透明。更新扩展时递增清单版本并运行 `node --test home/dot/zen-browser/live-theme/test.js`。
