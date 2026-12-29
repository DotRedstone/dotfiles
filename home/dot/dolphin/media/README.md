# Dolphin 媒体转换

[Dolphin 入口](../default.nix) 已导入 `./media/media.nix`。
菜单沿用 Dolphin 的主题和图标，开始和完成信息通过桌面通知显示。
输出在原目录生成，保留原件，遇到同名目标则停止。转换后文件可能更大。

| 输入 | 操作 | 副本 |
| --- | --- | --- |
| JPEG、PNG、WebP | 另存为 WebP | `-converted.webp`，质量 85 |
| 同上 | 长边缩至 1920 像素 | `-1920.png`，等比且不放大小图 |
| MP4、MOV、MKV、WebM | 另存为兼容 MP4 | `-compatible.mp4`，H.264、yuv420p，有音频时转双声道 AAC |

图片只取首帧，视频只取首个非封面视频流和首个音轨，不保留字幕、章节或全部元数据。

## 文件边界

每个用户同时只运行一个转换。仅处理主目录内与主目录同挂载的普通文件，
排除[云盘入口及子目录](../cloud_paths.py)（含掉挂时）、符号链接和多重硬链接。支持本地 Btrfs、ext4、XFS，
要求支持匿名临时文件和硬链接。FFmpeg 通过文件描述符读写，解码和视频编码
各设两线程，滤镜和音频编码各设一线程。成功后通过硬链接发布副本。

## 验证与回退

在本目录运行 `nix-instantiate --parse media.nix >/dev/null` 和
`python3 -B test.py`。测试需要 PATH 中有 FFmpeg、ffprobe 和 true，
在 `work/` 内临时生成图片和一秒纯色视频，用 true 代替通知程序，以模拟挂载 ID
检查跨挂载拒绝。运行 `home-manager build --flake .#dot@warden`，
应用后在 Dolphin 单选和多选合成文件，检查菜单、通知和同名保护。
移除导入并重新应用 Home Manager 即可撤销菜单，已有副本保留。
