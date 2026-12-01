# 在服务器上维护 NixOS 配置

服务器上的 `~/servers` 是 `~/Projects/dotfiles-servers/servers` 的快捷链接；该副本
使用 sparse checkout，指向 `DotRedstone/dotfiles` 的 `main` 分支。操作前先核对
本机是否有这份副本、分支及工作区状态：

```bash
cd ~/servers
git status --short
git branch --show-current
```

不要用服务器副本覆盖未提交改动。配置以工作站仓库的已审核提交为来源；服务器
工作副本仅用于受控拉取和验证。

## 修改与应用

先在工作站的完整仓库修改职责明确的模块，按 [服务器 Agent 指南](../AGENTS.md)
验证并提交。随后在目标主机核对当前 generation、SSH 回退路径及服务状态，
再拉取已审核提交。不同主机的构建入口不同：

| 主机 | 构建与部署入口 |
| --- | --- |
| `repeater` | `servers/flake.nix` 直接输出 `nixosConfigurations.repeater`；测试与回退命令见 [迁移说明](./repeater-migration.md) |
| `conduit`、`hopper` | `servers/flake.nix` 仅导出 `lib.mkConduit`、`lib.mkHopper`；使用已锁定公开修订的独立私有 overlay，见 [示例与边界](../private-overlay.example/README.md) |
| `target` | 已退役，不再作为部署目标 |

部署前先 `nixos-rebuild test`，确认第二个 SSH 会话、监听端口及受影响服务
正常后才执行 `switch`。硬件迁移和磁盘分区另按主机迁移文档操作。

## 提交配置

配置、模块和 SOPS 密文可以提交；运行数据、解密密钥、`.env`、数据库转储以及
`/nix/store` 中的文件绝不能提交。在工作站检查差异、验证并提交后再推送：

```bash
cd /home/dot/.dotfiles
git diff
git add servers/hosts/hopper/jupyter/service.nix
git commit -m 'fix(hopper): 调整 JupyterHub 服务'
git push
```

服务器 checkout 以只读拉取为目标，不配置 GitHub 写入凭据；这样 SSH 主机失陷时
不会同时泄露仓库写权限。

## 回滚

如果 `switch` 后服务异常，选择上一个 NixOS generation，或通过 SSH 运行：

```bash
sudo nixos-rebuild switch --rollback
```

这只回滚系统 generation，不会抹掉 Git 工作副本中的未提交修改。先用 `git diff`
保存或提交变更，再处理配置差异。

## 声明与现网状态

`repeater` 已有 Flake 输出；远程激活及 AstrBot 用户服务的过渡状态见
[收编卡](../inventory/repeater.md)。构建、`test`、`switch` 和业务验收分别记录，
不要把源码存在或 SSH 可达当成现网验收。
