# beacon 状态卡

`beacon` 是 Apple Silicon Mac mini，运行原生 macOS；仓库根目录
[`hosts/beacon`](../../hosts/beacon/README.md) 已包含独立的 nix-darwin / Home Manager
配置。Minecraft 与 AI 模块保留为待迁移草案，默认关闭。

它**不属于** `servers/flake.nix` 管理的 NixOS 云服务器，也不应在此处重复创建
`servers/hosts/beacon`。2026-12-21 通过 SSH 确认实机已启用 nix-darwin，
`dot` 为主用户。实机的工作目录与已推送修订可能不同，更新前按
[验证与更新](../../hosts/beacon/README.md#验证与更新) 核对。
