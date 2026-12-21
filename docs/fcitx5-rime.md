# 输入法配置 (Fcitx5 & Rime)

输入法配置采用了高度原子化的模块设计，确保 Fcitx5 框架、Rime 引擎与 DMS 主题之间解耦。

## 模块职责

| 模块 | 职责 |
| :--- | :--- |
| `env.nix` | 定义 IM 环境变量（在 Wayland 下不设置 GTK_IM_MODULE 以使用原生前端） |
| `config/behavior.nix` | Fcitx5 基础行为设置 (CapsLock 处理, 输入状态共享) |
| `config/hotkeys.nix` | Fcitx5 触发键与切换键定义 |
| `rime/schema.nix` | Rime 方案选择与分页设置 |
| `rime/patches/` | Rime 原子化补丁集 (按键绑定、处理器、模式识别) |
| `theme.nix` | 设置 Classic UI 明暗主题和兼容回退 |

## Rime 行为补丁 (Patches)

- **方案**: 雾凇拼音 (`rime_ice`)。
- **分页**: `page_size: 10`。
- **快捷键映射**:
  - `;`: 选择第 2 个候选词。
  - `'`: 选择第 3 个候选词。
  - `[`: 提交首字。
  - `]`: 提交尾字。
  - `Shift`: 提交原始编码 (`commit_code`)。
- **CapsLock 行为**: 在 Fcitx5 中设为 `None`，完全交由 Rime 处理中英文切换。

## 部署与输入中断

Home Manager 比较 librime、方案数据、两个自定义 YAML 和 Lua 入口。输入未变且主要产物存在时，跳过部署与 Fcitx5 重启。变更这些输入后应先结束当前的组合输入，再执行 `hms`。外部词库不参与比较，修改后使用 Rime 的重新部署功能。

QQ 与 Codex 桌面入口使用原生 Wayland 输入通道。排查偶发字母直出时，区分 Shift 提交整串编码、窗口失焦和部分按键绕过输入法。可以用 `pgrep -x '.fcitx5-wrapped'` 核对切换前后的进程号，无需记录输入内容。

## 候选框主题

明暗切换、热重载及微信 XWayland 黑角处理见 [Fcitx5 与 DMS 主题同步](./fcitx5-noctalia.md)
和[微信集成说明](./wechat.md)。
