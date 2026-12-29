# Dolphin 本地 PDF 操作

[Dolphin 入口](../default.nix) 已导入 `./pdf/actions.nix`。模块通过 Home Manager 安装两个「处理文件」服务菜单，私有启动脚本引用 PyQt6、Qt Base 和 Poppler 工具，无需修改全局 PATH 或快捷键。

- 选中至少两张 PNG、JPEG 图片，选择「图片生成 PDF」。每张图片按 144 dpi 单独成页，应用方向信息。
- 选中至少两份 PDF，选择「合并 PDF」。`pdfunite` 直接合并页面，保留已有文本。加密文件不受支持，书签、表单和签名不保证保留。

预览按文件名自然排序，同名时按完整路径排序。列表显示各自目录，Esc 取消。确认后在排序首项所在目录生成「图片合集.pdf」或「合并文档.pdf」。已有同名文件时预览带编号的新名称。若确认后目标被占用，操作失败并保留现有文件。

## 本地边界

只处理显式选择的本机绝对路径或本机文件 URL。拒绝[云盘入口及子目录](../cloud_paths.py)（含掉挂时）、符号链接、非常规文件及本地文件系统允许列表以外的挂载。通过 Linux 挂载 ID 逐级检查并固定文件描述符，预览后替换路径不会切换输入。原文件仍可能被其他程序原地修改。

输出目录须支持 `O_TMPFILE` 和硬链接。匿名文件写入完成、同步且通过页数校验后才发布，失败时关闭描述符自动回收。大量文件受进程文件描述符上限约束。

## 验证与回退

在本目录使用已提供 PyQt6 和 Poppler 工具的环境运行：

```sh
nix-instantiate --parse actions.nix >/dev/null
mkdir -p work
HOME="$PWD/work" TMPDIR="$PWD/work" QT_QPA_PLATFORM=offscreen python3 -B test_merge.py -v
```

回归使用合成文件和模拟挂载类型。构建 Home Manager，在 Dolphin 验证菜单筛选、混选 PNG 和 JPEG、键盘取消、明暗配色及输出路径。移除该导入并重新应用 Home Manager 即可撤下菜单，已生成的 PDF 保留。
