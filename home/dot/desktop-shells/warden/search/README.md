# Warden 启动器本地文件检索

[Home Manager 模块](search.nix)默认关闭，目录列表默认为空。由桌面维护者在
[桌面入口](../../default.nix)的 `imports` 加入 `./warden/search/search.nix`。
仅在确认本地路径后，在独立的用户配置模块中显式启用。以下为合成示例。

```nix
warden.search = {
  enable = true;
  directories = [ "Study/计算机网络" "Local Notes" ];
};
```

目录相对家目录，不展开环境变量、通配符或 `~`。不得指定家目录本身、绝对路径、
隐藏路径、重复或相互包含的目录。目录名会进入 Nix store，避免使用敏感标识。
Warden 的 `/home` 应为本地 Btrfs。包括持久化目录在内的独立挂载点一律跳过，
即使与家目录在同一设备也不例外。全部目录不合格时服务退出，禁止自动扩大范围。

## 运行边界

DMS 2 `9f39bde` 通过 PATH 探测 `dsearch`，以 `version --json` 的 `index_schema`
决定是否传递类型。模块只发布受限客户端，不同时安装上游用户服务。
`/f 第一章` 传递 `-t file`，`/d 计算机网络` 传递 `-t dir`，查询至少两个字符。
客户端保留 `hits[].id`、`score` 与 `locations.doc_type` 的结构。
不修改快捷键、应用搜索、布局和“全部”模式偏好。若用户已在“全部”中允许文件或目录，
DMS 也会调用后端。

- 上游 `dux-search 2.2.0` 直接遍历会跟随目录链接。因而[服务](search.py)从家目录描述符开始，
  通过 `openat2` 拒绝跨挂载点、符号链接和向上逃逸。只枚举普通文件与目录，跳过隐藏项、
  缓存、依赖目录、常见构建目录及不可读目录。每个根最多深入 8 层，每轮合计超过 50,000 个目录项即停止服务。
- `warden-search.service` 在私有 `$XDG_RUNTIME_DIR/warden-search` 下生成空目录与零字节占位文件。
  `dsearch serve` 只索引这棵树，使用独立空 HOME、Unix 套接字和一个索引工作线程，
  关闭正文、EXIF、扩展属性和自动监视。原件大小和修改时间不参与索引，相应排序不能反映实际属性。
  Go 并行度上限为 2，服务 CPU 配额为一个核，内存上限为 256 MiB。
- 每 120 秒重新列举允许目录，有变化才请求异步 `index sync`。首次索引完成前请求可能失败。
  返回命中前重新核查原路径和类型，删除或改成链接的旧路径会被过滤。
  DMS 随后按路径打开对象，查询后的文件替换仍可能影响打开结果。

## 隔离验证与回退

在本目录执行。需要锁定的 Nix 输入和包已在本机、Btrfs 工作目录、jq、util-linux
以及可用的用户与挂载命名空间。测试只使用 `work/` 下的合成目录，不启动桌面或用户单元。

```bash
mkdir -p work
nix --offline eval --impure --no-write-lock-file --json --file check.nix > work/checked.json
"$(jq -r .python work/checked.json)" -I check.py "$(jq -r .dsearch work/checked.json)"
```

[求值检查](check.nix)覆盖默认关闭、合法配置和无效列表。
[服务回归](check.py)将刷新间隔缩短至 1 秒，检查真实 CLI 的版本、配置解析、目录和文件类型、
中文、空格、重名、改名、删除、正文与标签零命中、权限、链接和同设备 bind mount。

集成后另行执行 `home-manager build --flake .#dot@warden`。获准部署后确认
`warden-search.service`、DMS 的 PATH 与实际文件模式，必要时重启 DMS 以重新探测。
回退时关闭 `warden.search.enable` 并重新应用 Home Manager，或恢复上一世代。
停止该用户服务后 systemd 清理其临时索引，无需删除个人文件或更改系统挂载。
