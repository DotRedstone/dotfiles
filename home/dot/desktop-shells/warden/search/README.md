# Warden 启动器本地文件检索

[桌面入口](../../default.nix)已导入 [Home Manager 模块](search.nix)。检索默认关闭，目录列表默认为空。
启用前须确认下述界面补丁已接入，并在独立的用户配置模块中明确指定本地目录。以下为合成示例。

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

## DMS 接入

[文件动作补丁](file-actions.patch)和受限客户端须配套使用。维护 [DMS 打包定义](../../dms-package.nix)
时保留参数 `enableSearch ? false`，由 [DMS 用户模块](../../dms.nix) 在导入时传入
`enableSearch = config.warden.search.enable;`。在 `warden/quick/controller.patch` 之后应用补丁。

```nix
${lib.optionalString enableSearch ''
  apply_ui_patch ${./warden/search/file-actions.patch}
''}
```

启用后，Home Manager 向 DMS 用户服务传入 `WARDEN_DSEARCH`。补丁通过该绝对路径
执行版本探测、查询与动作复查，缺少路径时停止探测，不回退到 PATH。
模块只发布受限客户端，不同时安装上游用户服务。

## 运行边界

DMS 2 `9f39bde` 使用 `version --json` 的 `index_schema` 核对类型过滤能力。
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
  命中附带设备号、inode 和纳秒级 ctime 组成的临时标识，不写入索引。
- 打开文件、打开所在目录、选择打开方式和启动终端前，客户端重新检查允许列表、
  挂载、符号链接、类型和标识。复查失败时刷新结果，旧查询或已关闭面板的回调不会触发打开。
  文件编辑或目录内容变化也可能使标识失效。复制路径仅处理文本。
  **外部应用仍按路径打开对象**，复查结束后再次发生的替换不受保护。

## 隔离验证与回退

在本目录执行。需要本地锁定的 Nix 输入、Python、Bash、Btrfs 工作目录、jq、util-linux
以及可用的用户与挂载命名空间。测试只使用 `work/` 下的合成目录，不启动桌面或用户单元。

```bash
mkdir -p work
nix --offline eval --impure --no-write-lock-file --json --file check.nix > work/checked.json
python=$(jq -r .python work/checked.json)
```

[求值检查](check.nix)覆盖默认关闭、环境变量合并、允许列表和无效输入。以下两项测试独立运行。

1. [动作回归](check-actions.js)需要 Node.js、GNU patch 和已包含 QuickCalc、尚未应用文件动作补丁的 DMS UI。
   若当前 `dms` 符合该条件，在本目录执行以下命令。它在临时副本中应用补丁，提取控制器函数，
   用固定后端响应和替身打开程序验证隔离 PATH、同名结果、改名、删除、替换、挂载和迟到回调。

   ```bash
   ui=$(dirname "$(dirname "$(readlink -f "$(command -v dms)")")")/share/quickshell/dms
   "$python" -I check.py --ui "$ui"
   ```

2. [真实服务回归](check.py)需要本地已有锁定的 `dux-search` 可执行文件。
   运行 `"$python" -I check.py "$(jq -r .dsearch work/checked.json)"`，
   将刷新间隔缩短至 1 秒，检查实际 CLI 的版本、配置解析、目录和文件类型、
   中文、空格、重名、改名、删除、正文与标签零命中、权限、链接和同设备 bind mount。

集成后在仓库根目录另行执行 `home-manager build --flake .#dot@warden`。
默认关闭时构建不覆盖可选 UI 补丁。按[桌面集成与验收](../../../../../docs/desktop-integration.md)部署后，
确认 `warden-search.service`、DMS 的 `WARDEN_DSEARCH` 和鼠标、键盘、菜单的实际行为。
回退时关闭 `warden.search.enable` 并按同一流程重新应用 Home Manager。
停止该用户服务后 systemd 清理其临时索引，无需删除个人文件或更改系统挂载。
