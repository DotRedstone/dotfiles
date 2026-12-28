# 密钥管理 (Secrets with Sops)

本仓库使用 [sops-nix](https://github.com/Mic92/sops-nix) 管理加密密钥，确保敏感信息（如 API Key、服务器地址）不会以明文形式提交至 Git。

## 管理规范

- **入口**: `home/dot/secrets/default.nix` 为 Home Manager 的密钥管理入口；
  服务器侧入口在各 `servers/hosts/<name>/default.nix`。
- **私钥位置**: `age` 私钥应存放于 `~/.config/sops/age/keys.txt`。
- **加密文件分布**: 按「谁使用」划分，而不是按文件类型划分。

| 位置 | 用途 | 使用方 |
| :--- | :--- | :--- |
| `secrets.yaml`（仓库根） | 主机地址：`vps/<name>` | `home/dot/secrets/` 声明，`home/dot/ssh/` 引用 |
| `secrets/desktop.yaml` | 桌面应用凭据（如 AI Key） | 桌面 Home Manager 模块 |
| `secrets/gdrive-mount.yaml` | Google Drive 直挂授权与根目录 | 桌面 Home Manager 模块 |
| `secrets/s3-mount.yaml` | S3 回退挂载凭据 | 桌面 Home Manager 模块 |
| `servers/secrets/<host>.yaml` | 单台服务器的密钥 | `servers/` 独立 Flake |

[云盘后端](maintenance.md#warden-云盘写回)决定渲染哪组凭据。直挂使用 `gdrive_*`，S3 回退使用 `s3_*`。令牌刷新只写入用户运行目录中的私有副本。

两条约束：

- 桌面侧只读根目录的 `secrets.yaml` 与 `secrets/`；服务器密钥不要混入根目录。
- `servers/` 是独立 Flake，其密钥规则写在 `servers/.sops.yaml`，与根 `.sops.yaml`
  互不覆盖。新增主机时两处都要确认 recipient 归属。

## 已定义的 Secret 框架

| 密钥名称 | 对应功能 |
| :--- | :--- |
| `deepseek_api_key` | 通过用户服务的 LoadCredential 提供给 DMS |
| `vps/beacon` | Mac mini 远程地址 |
| `vps/conduit` | 节点服务器远程地址 |
| `vps/hopper` | 备份服务器远程地址 |
| `vps/repeater` | 辅助服务器地址 |

> 已退役主机的密钥应连同 `servers/secrets/<host>.yaml` 与 `servers/.sops.yaml`
> 中的 `creation_rule` 一并删除，不要只删 Nix 引用而留下密钥文件。

## 安全禁令

- **禁止提交私钥**: 严禁将 `keys.txt` 或其内容通过 Git 提交。
- **禁止提交运行时缓存**: 如解密后的临时文件或应用生成的 Token 缓存。
- **诊断说明**: 若应用提示密钥缺失，请检查 `sops-nix` 服務是否正常。运行 `ls -l ~/.config/sops-nix/secrets` 查看密钥是否已解密并挂载。

## 仓库健康检查 (Repo Hygiene)

在提交代码前，建议运行以下脚本以确保没有误提交明文密钥或错误的持久化路径：

```bash
./scripts/check-repo-hygiene.sh
```

脚本依赖 Git、Bash、jq 和 yq-go v4。它分别检查暂存区和工作区已跟踪文件的
凭据模式与禁用持久化路径，并检查危险文件名。被忽略的本地文件仅提示，强制
加入暂存区的危险文件会阻止检查通过。

对密钥 YAML，脚本检查每个业务值、MAC 的密文结构及 age 收件人字段。它不调用
私钥，无法验证密文完整性或恢复能力。运行 `./scripts/test-repo-hygiene.sh`
可用合成数据验证暂存区和工作区内容不一致时的行为。

相关链接：
- [持久化存储](./impermanence.md)
- [DMS 视觉系统](./dms.md)
