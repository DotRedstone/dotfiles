# Dolphin 缩略图验证

[设置模块](../settings.nix) 在激活时合并 `dolphinrc` 的 `[PreviewSettings] Plugins`，补齐 `ffmpegthumbs` 和 `gsthumbnail`。手动移除这两项后，下次激活会重新加入。全局视图的 `[Dolphin] PreviewsShown` 只在首次创建视图文件时初始化。已有视图关闭预览时，需在 Dolphin 中打开预览才能显示缩略图。

升级 [Dolphin 包装器](../packages.nix) 后，按以下步骤检查。

1. 用临时 HOME、独立 XDG 缓存和运行目录、私有 D-Bus 会话及 `QT_QPA_PLATFORM=offscreen` 运行测试。沿用包装器的 Qt 插件路径。仅使用本地合成样本，避免访问云盘或修改远程预览限制。
2. 用 `KIO::PreviewJob::availableThumbnailerPlugins()` 核对插件 ID 和 MIME 类型。分别测试空配置、旧预设和带自定义插件的名单，重复执行设置模块的 Python 部分，检查无重复项、无关键和原有视图保持不变。
3. 将测试程序的应用名设为 `dolphin`，调用 `KIO::filePreview` 时省略插件参数，让 KIO 读取配置。用中文文件名的 PDF、MP4 和 PNG 对比迁移前后结果。每组使用独立空缓存，检查 `gotPreview` 返回的非空图像及其内容，并记录 `failed` 信号。插件枚举只能确认发现情况，实际解码需要逐种验证。
