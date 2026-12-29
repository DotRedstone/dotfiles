# Zathura 图表保护

Matugen 使用[本地模板](./zathurarc.template)生成 `~/.config/zathura/warden-theme`。阅读器只加载该文件，避免旧社区模板覆盖纸面。明暗模式下窗口、纸面和目录均使用不透明的 `surface`，状态栏和输入栏使用不同层级的表面色。搜索高亮在纸面上混合，避免遮住文字。更换模板后需重新生成配色并重新打开阅读器。

[入口](./default.nix) 将渲染器和 MuPDF 插件配套打包。[核心补丁](./recolor.patch) 在重着色和图片保护都开启时给 Cairo 渲染目标附加区域。核心合并图片和图表矩形，按扫描行跳过原色像素。图表不进入图片复制或导出列表。

[MuPDF 补丁](./mupdf.patch) 在文档锁内复用首次渲染的显示列表。[识别逻辑](./charts.h) 按页面坐标聚合绘制路径，纳入附近的短标签和图例。缩放时只换算保护区，释放页面时清理缓存。单页候选组超过 64 时放弃图表识别，最多缓存 16 个图表区域。原有图片保护独立生效。

单条开放折线或曲线需要至少三个邻近标注。长图例仅在绘制范围内保留，跨界长段落会阻止识别。几何规则无法可靠区分所有表格、装饰框、曲线和正文。图表区域保留原始底色，包含白色留白。需要核对数据颜色时用 `Ctrl+R` 对照。仅撤销图表适配时移除入口的 `package` 覆盖及对应包定义，保留 `recolor-reverse-video`，重新应用 Home Manager 并重新打开阅读器。

升级后在仓库根目录运行以下检查。

```bash
nix build --impure -f ./home/dot/zathura/tests --no-link -L
home-manager build --flake .#dot@warden --no-out-link
```

应用 Home Manager 并生成主题后，运行 `python3 home/dot/zathura/tests/check-active.py`。该检查核对当前用户软件包、Matugen 输入输出和实际背景色，能发现旧部署覆盖模板或插件的情况。

离屏测试使用合成 PDF，核对保护区、缩放缓存和两条重着色路径的整页像素。计时只包含图表识别或缓存坐标换算。实际阅读还需检查旋转、双栏排版和复杂图例。
