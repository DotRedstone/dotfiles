# beacon 状态卡

`beacon` 是 Apple Silicon Mac mini，运行原生 macOS；仓库根目录
[`hosts/beacon`](../../hosts/beacon/README.md) 已包含独立的 nix-darwin / Home Manager
配置。Minecraft 与 AI 模块保留为待迁移草案，默认关闭。

它**不属于** `servers/flake.nix` 管理的 NixOS 云服务器，也不应在此处重复创建
`servers/hosts/beacon`。2026-12-01 通过 SSH 只读核对：实机使用 `agent` 用户，
当时尚未安装 Nix；Minecraft 与 OpenClaw 仍由实机原有方式运行。该观察不代表
之后的运行状态。根目录配置已按实机用户调整，首次切换仍待执行。
