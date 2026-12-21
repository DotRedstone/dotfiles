# Warden Live

SDDM 的 Qt 6 登录主题。使用本地时间在 05、08、17 和 20 时切换晨、昼、暮、夜四套山湖与配色。按原稿分离云、水面和流星，动画间保留静止期。登录前不读取用户家目录中的壁纸或 DMS 配色文件。用户头像由 SDDM 提供，无专属头像时使用狐狸。

登录与会话均由 SDDM 提供。会话索引来自原生模型，认证只调用 SDDM 登录接口。电源动作需确认。测试模式下电源能力和登录结果取决于测试后端。不得在测试模式输入真实密码。

在仓库根目录预览和检查系统构建计划。

```sh
sddm-greeter-qt6 --test-mode --theme "$PWD/modules/system/desktop/warden-live"
nixos-rebuild dry-run --flake .#warden --no-write-lock-file
```

在 [sddm.nix](../sddm.nix) 将 `useWardenLive` 设为 `false` 并重新构建，可恢复 SilentSDDM 的 rei 主题。主题不更改 systemd-boot、PAM 或 DMS 锁屏。

## 素材来源

山湖、狐狸和花瓣取自 Warden-Live 原始设计包的静态矢量稿。操作图标来自 MonetCraft Solid 的 Material Symbols Rounded 轮廓，见 [Apache 2.0](Apache-2.0.txt)。NixOS 雪花基于 Simon Frankau 和 Tim Cuthbertson 的 [NixOS artwork](https://github.com/NixOS/nixos-artwork)。Niri 标志使用 MonetCraft 的单色改绘，保留 CC BY-SA 4.0，来源和许可见 [Symbols.tsv](Symbols.tsv)。未引入预览用的账号、头像照片、文字轮廓或系统世代数据。
