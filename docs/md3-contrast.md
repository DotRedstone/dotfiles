# MD3E 离线配色检查

[检查脚本](../scripts/check-md3-contrast.py)只依赖 Python 3 标准库。它只读显式指定的 UTF-8 JSON 文件或标准输入，不查找用户缓存，不调用 DMS、Matugen 或主题钩子。

## 运行

在仓库根目录执行。将 `palette.json` 替换为待检查的色板副本。

```bash
python3 scripts/check-md3-contrast.py palette.json
python3 scripts/check-md3-contrast.py --json - < palette.json
```

无需准备文件即可运行[合成测试](../scripts/test-md3-contrast.py)，或将测试中的黑白色板送入检查器。

```bash
python3 -IB scripts/test-md3-contrast.py -v
python3 -IB -c 'import json, runpy; print(json.dumps(runpy.run_path("scripts/test-md3-contrast.py")["palette"]()))' |
  python3 -IB scripts/check-md3-contrast.py -
```

黑白色板预期通过 58 对，每对为 21∶1。

## 输入与规则

沿用 [DMS 色板读取方式](../home/dot/zen-browser/live-theme/host.py)，要求 `colors.light` 与 `colors.dark` 各自为对象，角色值为不透明的 `#RRGGBB`，十六进制字母大小写均可。顶层 `mode` 仅表示当前模式，检查时忽略它和配对表以外的字段。两组独立检查，不互相补色。

每组检查 29 对。下表中 `X` 依次代表 `primary`、`secondary`、`tertiary`、`error`。

| 前景 | 背景 | 最低对比度 |
| --- | --- | --- |
| `on_surface`、`on_surface_variant` | 分别对照 `surface`、`surface_dim`、`surface_bright` 及 `surface_container` 的 lowest、low、默认、high、highest 五档 | 4.5∶1 |
| `on_surface_variant` | `surface_variant` | 4.5∶1 |
| `inverse_on_surface` | `inverse_surface` | 4.5∶1 |
| `on_X`、`on_X_container` | 分别对应 `X`、`X_container` | 4.5∶1 |
| `primary`、`error` | `surface` | 4.5∶1 |
| `outline` | `surface` | 3∶1 |

将 sRGB 通道除以 255 得到 `c`。当 `c ≤ 0.04045` 时取 `c / 12.92`，否则取 `((c + 0.055) / 1.055) ^ 2.4`。用线性通道计算相对亮度 `L = 0.2126 R + 0.7152 G + 0.0722 B`。对比度为 `(较亮 L + 0.05) / (较暗 L + 0.05)`，按未舍入值判定，等于阈值时通过。

这些阈值用于普通文字和控件轮廓的静态检查。透明叠加、壁纸、交互态、终端 ANSI 色与应用实际渲染不在检查范围内。

## 结果与退出状态

| 退出码 | 含义 |
| --- | --- |
| `0` | 两组完整，全部达标 |
| `1` | 数据完整，至少一对低于阈值 |
| `2` | 参数、读取、JSON、结构或颜色有误，或缺少必要数据。与低对比度同时出现时优先返回 2 |

文本模式在标准输出列出状态、模式、前景 / 背景、比值和阈值，数据错误写到标准错误。`--json` 在标准输出返回单个对象。参数用法错误由命令行解析器写到标准错误。

- `exit_code` 与进程退出码一致。`summary` 按 `pass`、`fail`、`skipped` 统计配对数。
- `checks` 每项含 `mode`、`foreground`、`background`、`ratio`、`minimum` 和 `status`。缺失或无效角色关联的配对标记为 `skipped`，比值为 `null`。无法读取的整组不生成配对，另一组照常检查。
- `errors` 按字段给出 `path` 和 `code`。错误码包括 `read_error`、`invalid_json`、`expected_object`、`missing`、`invalid_color`。根级错误用 `$` 标记。
