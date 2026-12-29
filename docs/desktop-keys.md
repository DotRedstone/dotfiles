# Niri 快捷键速查表 · DMS 默认布局

共 **83** 个声明，`Mod` 对应 `Super`。按源码顺序列出，包括快捷键面板隐藏项。
范围限于仓库入口及其启用的 include。本机已有的 DMS 绑定可能保留个人修改。

在仓库根目录运行以下命令生成本页，需 Python 3.11+ 和 libxkbcommon。

```bash
python3 scripts/desktop_keys.py --markdown
```

去掉 `--markdown` 可单独查重。退出码 0 表示已解析范围内无冲突，1 表示冲突，2 表示检查不完整。
用 `--layout clavis` 单独检查旧样本。完整 KDL 语法和实际按键响应需另行验证。

## Niri 主配置（75）

| 快捷键 | 功能 | 属性 | 来源 |
| --- | --- | --- | --- |
| `Mod+Slash` | DMS 快捷键面板 | 不连发 | [config.kdl:124](../home/dot/niri/config.kdl#L124) |
| `Mod+Return` | 终端 | — | [config.kdl:130](../home/dot/niri/config.kdl#L130) |
| `Mod+W` | Zen Browser | — | [config.kdl:133](../home/dot/niri/config.kdl#L133) |
| `Mod+E` | 文件 | — | [config.kdl:134](../home/dot/niri/config.kdl#L134) |
| `Mod+Space` | 切换输入法 | 不连发、应用不可禁用 | [config.kdl:137](../home/dot/niri/config.kdl#L137) |
| `Mod+Shift+F6` | 连点器开关 | 不连发、应用不可禁用 | [config.kdl:141](../home/dot/niri/config.kdl#L141) |
| `Mod+Shift+M` | 回收外接屏工作区 | 不连发 | [config.kdl:145](../home/dot/niri/config.kdl#L145) |
| `Mod+C` | 复制 | 不连发 | [config.kdl:150](../home/dot/niri/config.kdl#L150) |
| `Mod+V` | 粘贴 | 不连发 | [config.kdl:151](../home/dot/niri/config.kdl#L151) |
| `Mod+X` | 剪切 | 不连发 | [config.kdl:152](../home/dot/niri/config.kdl#L152) |
| `Mod+Z` | 撤销 | 不连发 | [config.kdl:153](../home/dot/niri/config.kdl#L153) |
| `Mod+Shift+Z` | 重做 | 不连发 | [config.kdl:154](../home/dot/niri/config.kdl#L154) |
| `Mod+A` | 全选 | 不连发 | [config.kdl:155](../home/dot/niri/config.kdl#L155) |
| `Mod+S` | 保存 | 不连发 | [config.kdl:156](../home/dot/niri/config.kdl#L156) |
| `Mod+Shift+V` | 纯粘贴 | 不连发 | [config.kdl:157](../home/dot/niri/config.kdl#L157) |
| `Mod+J` | 下窗口 | — | [config.kdl:160](../home/dot/niri/config.kdl#L160) |
| `Mod+K` | 上窗口 | — | [config.kdl:161](../home/dot/niri/config.kdl#L161) |
| `Mod+H` | 左列 | — | [config.kdl:164](../home/dot/niri/config.kdl#L164) |
| `Mod+L` | 右列 | — | [config.kdl:165](../home/dot/niri/config.kdl#L165) |
| `Mod+WheelScrollDown` | 右列 | — | [config.kdl:166](../home/dot/niri/config.kdl#L166) |
| `Mod+WheelScrollUp` | 左列 | — | [config.kdl:167](../home/dot/niri/config.kdl#L167) |
| `Mod+Shift+J` | 窗口下移 | — | [config.kdl:170](../home/dot/niri/config.kdl#L170) |
| `Mod+Shift+K` | 窗口上移 | — | [config.kdl:171](../home/dot/niri/config.kdl#L171) |
| `Mod+Shift+H` | 列左移 | — | [config.kdl:174](../home/dot/niri/config.kdl#L174) |
| `Mod+Shift+L` | 列右移 | — | [config.kdl:175](../home/dot/niri/config.kdl#L175) |
| `Mod+Ctrl+H` | 移到左屏 | — | [config.kdl:176](../home/dot/niri/config.kdl#L176) |
| `Mod+Ctrl+L` | 移到右屏 | — | [config.kdl:177](../home/dot/niri/config.kdl#L177) |
| `Mod+Q` | 关闭 | — | [config.kdl:180](../home/dot/niri/config.kdl#L180) |
| `Mod+F` | 最大化列 | — | [config.kdl:181](../home/dot/niri/config.kdl#L181) |
| `Mod+Shift+F` | 全屏 | — | [config.kdl:182](../home/dot/niri/config.kdl#L182) |
| `F11` | 全屏 | — | [config.kdl:183](../home/dot/niri/config.kdl#L183) |
| `Mod+Comma` | 合并入列 | — | [config.kdl:184](../home/dot/niri/config.kdl#L184) |
| `Mod+Period` | 移出列 | — | [config.kdl:185](../home/dot/niri/config.kdl#L185) |
| `Mod+Alt+F` | 居中 | — | [config.kdl:188](../home/dot/niri/config.kdl#L188) |
| `Mod+Tab` | 总览 | — | [config.kdl:189](../home/dot/niri/config.kdl#L189) |
| `Mod+Shift+Space` | 浮动 | — | [config.kdl:190](../home/dot/niri/config.kdl#L190) |
| `Mod+Alt+WheelScrollDown` | 下工作区 | — | [config.kdl:193](../home/dot/niri/config.kdl#L193) |
| `Mod+Alt+WheelScrollUp` | 上工作区 | — | [config.kdl:194](../home/dot/niri/config.kdl#L194) |
| `Mod+1` | 工作区 1 | — | [config.kdl:196](../home/dot/niri/config.kdl#L196) |
| `Mod+2` | 工作区 2 | — | [config.kdl:197](../home/dot/niri/config.kdl#L197) |
| `Mod+3` | 工作区 3 | — | [config.kdl:198](../home/dot/niri/config.kdl#L198) |
| `Mod+4` | 工作区 4 | — | [config.kdl:199](../home/dot/niri/config.kdl#L199) |
| `Mod+5` | 工作区 5 | — | [config.kdl:200](../home/dot/niri/config.kdl#L200) |
| `Mod+6` | 工作区 6 | — | [config.kdl:201](../home/dot/niri/config.kdl#L201) |
| `Mod+7` | 工作区 7 | — | [config.kdl:202](../home/dot/niri/config.kdl#L202) |
| `Mod+8` | 工作区 8 | — | [config.kdl:203](../home/dot/niri/config.kdl#L203) |
| `Mod+9` | 工作区 9 | — | [config.kdl:204](../home/dot/niri/config.kdl#L204) |
| `Mod+0` | 工作区 10 | — | [config.kdl:205](../home/dot/niri/config.kdl#L205) |
| `Mod+Alt+1` | 将列移至工作区 1，保持焦点 | 面板隐藏 | [config.kdl:209](../home/dot/niri/config.kdl#L209) |
| `Mod+Alt+2` | 将列移至工作区 2，保持焦点 | 面板隐藏 | [config.kdl:213](../home/dot/niri/config.kdl#L213) |
| `Mod+Alt+3` | 将列移至工作区 3，保持焦点 | 面板隐藏 | [config.kdl:217](../home/dot/niri/config.kdl#L217) |
| `Mod+Alt+4` | 将列移至工作区 4，保持焦点 | 面板隐藏 | [config.kdl:221](../home/dot/niri/config.kdl#L221) |
| `Mod+Alt+5` | 将列移至工作区 5，保持焦点 | 面板隐藏 | [config.kdl:225](../home/dot/niri/config.kdl#L225) |
| `Mod+Alt+6` | 将列移至工作区 6，保持焦点 | 面板隐藏 | [config.kdl:229](../home/dot/niri/config.kdl#L229) |
| `Mod+Alt+7` | 将列移至工作区 7，保持焦点 | 面板隐藏 | [config.kdl:233](../home/dot/niri/config.kdl#L233) |
| `Mod+Alt+8` | 将列移至工作区 8，保持焦点 | 面板隐藏 | [config.kdl:237](../home/dot/niri/config.kdl#L237) |
| `Mod+Alt+9` | 将列移至工作区 9，保持焦点 | 面板隐藏 | [config.kdl:241](../home/dot/niri/config.kdl#L241) |
| `Mod+Alt+0` | 将列移至工作区 10，保持焦点 | 面板隐藏 | [config.kdl:245](../home/dot/niri/config.kdl#L245) |
| `Mod+Minus` | 列宽- | — | [config.kdl:250](../home/dot/niri/config.kdl#L250) |
| `Mod+Equal` | 列宽+ | — | [config.kdl:251](../home/dot/niri/config.kdl#L251) |
| `Mod+Shift+Minus` | 窗口高- | — | [config.kdl:254](../home/dot/niri/config.kdl#L254) |
| `Mod+Shift+Equal` | 窗口高+ | — | [config.kdl:255](../home/dot/niri/config.kdl#L255) |
| `Mod+Shift+S` | 区域截图标注 | — | [config.kdl:258](../home/dot/niri/config.kdl#L258) |
| `Mod+Shift+A` | 快速区域截图 | — | [config.kdl:262](../home/dot/niri/config.kdl#L262) |
| `Mod+Shift+W` | 窗口截图 | — | [config.kdl:266](../home/dot/niri/config.kdl#L266) |
| `Mod+Shift+O` | 区域文字识别 | — | [config.kdl:270](../home/dot/niri/config.kdl#L270) |
| `Print` | 全屏截图 | — | [config.kdl:274](../home/dot/niri/config.kdl#L274) |
| `XF86AudioRaiseVolume` | 音量+ | 锁屏可用 | [config.kdl:279](../home/dot/niri/config.kdl#L279) |
| `XF86AudioLowerVolume` | 音量- | 锁屏可用 | [config.kdl:283](../home/dot/niri/config.kdl#L283) |
| `XF86AudioMute` | 静音 | 锁屏可用 | [config.kdl:287](../home/dot/niri/config.kdl#L287) |
| `XF86AudioMicMute` | 麦克风 | 锁屏可用 | [config.kdl:291](../home/dot/niri/config.kdl#L291) |
| `XF86MonBrightnessUp` | 亮度+ | 锁屏可用 | [config.kdl:295](../home/dot/niri/config.kdl#L295) |
| `XF86MonBrightnessDown` | 亮度- | 锁屏可用 | [config.kdl:299](../home/dot/niri/config.kdl#L299) |
| `XF86PowerOff` | 电源键（锁屏息屏或唤醒屏幕） | 面板隐藏、锁屏可用 | [config.kdl:304](../home/dot/niri/config.kdl#L304) |
| `Mod+Shift+E` | 退出 Niri | — | [config.kdl:308](../home/dot/niri/config.kdl#L308) |

## DMS 桌面外壳（8）

| 快捷键 | 功能 | 属性 | 来源 |
| --- | --- | --- | --- |
| `Mod+B` | 剪贴板 | — | [dms-binds.kdl:2](../home/dot/desktop-shells/dms-binds.kdl#L2) |
| `Mod+I` | 桌面中枢 | — | [dms-binds.kdl:3](../home/dot/desktop-shells/dms-binds.kdl#L3) |
| `Mod+N` | 通知 | — | [dms-binds.kdl:4](../home/dot/desktop-shells/dms-binds.kdl#L4) |
| `Mod+P` | 电源 | — | [dms-binds.kdl:5](../home/dot/desktop-shells/dms-binds.kdl#L5) |
| `Mod+R` | 启动器 | — | [dms-binds.kdl:6](../home/dot/desktop-shells/dms-binds.kdl#L6) |
| `Mod+Shift+N` | 控制中心 | — | [dms-binds.kdl:7](../home/dot/desktop-shells/dms-binds.kdl#L7) |
| `Mod+Shift+P` | 冻结画面标注 | — | [dms-binds.kdl:8](../home/dot/desktop-shells/dms-binds.kdl#L8) |
| `Mod+Shift+Slash` | DMS 快捷键面板 | — | [dms-binds.kdl:9](../home/dot/desktop-shells/dms-binds.kdl#L9) |

## 未展开的 include

- home/dot/niri/config.kdl:23 的生成文件 home/dot/niri/noctalia.kdl 缺失，未检查其内容
- home/dot/niri/config.kdl:329 的生成文件 home/dot/niri/dms/wpblur.kdl 缺失，未检查其内容
- home/dot/niri/config.kdl:330 的生成文件 home/dot/niri/dms/windowrules.kdl 缺失，未检查其内容
- home/dot/niri/config.kdl:331 的生成文件 home/dot/niri/warden-surface-colors.kdl 缺失，未检查其内容
- home/dot/niri/config.kdl:410 的生成文件 home/dot/niri/dms/cursor.kdl 缺失，未检查其内容
