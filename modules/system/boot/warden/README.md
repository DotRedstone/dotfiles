# Warden Live 启动界面

[系统模块](live.nix) 只在 Warden 启用。设计沿用 Warden Live 的世代选择稿和 [SDDM 山湖素材](../../desktop/warden-live/README.md#素材来源)。时钟使用 UTC 硬件时间和固定 UTC+8 偏移，上海时间 05、08、17、20 时切换晨、昼、暮、夜。若改用本地硬件时钟或更换时区，需同步调整 [固件时间](menu.c) 和 [initrd 时段](phase.sh)。启动前使用四套静态色板。

世代菜单用独立计时器控制四秒超时，方向键取消倒计时并在约 200 毫秒内过渡高亮。动画仅重绘变化行，回车和 Esc 无需等待。Plymouth 在前 28 次刷新中淡入花形与旋转的雪花，随后轻微浮动并平滑推进进度。输入提示会立即结束入场动画。

开机进度填充与轨道同步淡入，宽度仍跟随进度回调。四时段对照、缩放和入场帧检查见[离线预览与回归](../../desktop/warden-live/README.md#离线预览与回归)。该工具仅回放启动画面的绘制逻辑，不运行固件菜单或安装程序。

开机时通过 `plymouth.use-simpledrm=1` 提前使用固件帧缓冲。i915 在切根后才加载，
等待原生显卡或设备超时可能错过整个动画。用 `journalctl -b -o short-monotonic`
对照 simpledrm、Plymouth 退出和 i915 接管的时间。验收应在登录界面出现前观察首帧，
仅检查服务状态或让测试机长时间等待根分区都无法确认这一点。

开机、关机和重启分别在 Plymouth 启动前执行 [时段选择](phase.sh)，避免跨时段
复用开机背景或依赖上一次启动留下的临时链接。若背景不可用，脚本回退到主题
自带的夜间山湖。关机和重启时徽标居中，背景向左裁切，避免日月与徽标重叠。
开机进度跟随 Plymouth 回调。关机和重启没有可靠的完成比例，改用轨道内往返的滑块，
动画不会延长系统退出时间。

## 安装与试启动

以下命令用于完整安装，`nixos-rebuild boot` 会切换默认系统世代，只有固件入口为单次生效。安装会按原来的五个世代限制更新 systemd-boot，并把独立菜单和约 30 MiB 的图形数据写到 ESP 的 `EFI/warden/`。新程序为未签名 x86-64 EFI 应用。启用 Secure Boot 时不要试启动。

```sh
nix build --no-write-lock-file --out-link result-warden .#nixosConfigurations.warden.config.system.build.toplevel
sudo nixos-rebuild boot --store-path "$(readlink -f result-warden)"
sudo ./result-warden/sw/bin/warden-boot trial
```

常规启动只显示一次 NixOS 世代菜单。方向键选择世代并取消倒计时，回车或超时
通过 [LoaderEntryOneShot](https://systemd.io/BOOT_LOADER_INTERFACE/) 将选择交给同一 ESP
上的 systemd-boot。成功传递选择且没有用户超时覆盖时，仅为本次启动设置易失的
`LoaderConfigTimeout=menu-disabled`，避免再次打开文字列表。不要用
`LoaderConfigTimeoutOneShot` 隐藏列表，systemd-boot 262 读取它时会强制显示菜单。

按 Esc 或传递选择失败时请求原版菜单显示十秒。固件中选择 Linux Boot Manager
可直接使用原版的一秒菜单。已有一次性请求、永久默认项覆盖、世代文件缺失、
默认项变化或图形界面不可用时，Warden 将控制权交还给 systemd-boot。

`trial` 仅为下一次开机设置 BootNext，已有一次性请求时停止。
试启动成功后可运行 `sudo warden-boot status` 检查 BootCurrent。只有本次从 Warden 启动时才可用 `sudo warden-boot default` 把入口放到首位。用 `sudo warden-boot restore` 取消 Warden 的一次性请求并将其移出启动顺序，保留其他固件入口的相对顺序。首次重启前从构建目录调用同名工具。

## 固件自动恢复原版启动顺序时

如果 `default` 已经核验成功，但冷启动后 `BootOrder` 又将 Linux Boot Manager
放到首位，可在确认 `trial` 能启动后执行 `sudo warden-boot auto`。该命令仅在 ESP
的 `EFI/warden/` 创建 `auto-next` 标记。通过 `sudo warden-boot status` 检查
`AutoNext=on`，并确认 `systemctl is-active warden-boot-next.service` 返回 `active`。

正常关机或重启时，服务在卸载 ESP 前为已注册的 Warden 入口设置一次性
`BootNext`，保留 `BootOrder`。已有 BootNext、LoaderEntryOneShot 或
LoaderConfigTimeoutOneShot 时跳过。正常运行期间手动停止服务不会写入变量。
断电、强制复位或未启用此服务的旧世代仍可能从原版入口启动。

下一次开机要核对 `BootCurrent` 是否匹配 Warden，并查看上次启动的
`journalctl -b -1 -u warden-boot-next.service`。单看服务启用状态无法证明固件
实际采用了请求。`sudo warden-boot restore` 同时移除自动标记并恢复原版入口。

## 独立试用镜像

保持系统世代不变时，试用目录中的菜单头 `WRDN000T` 只将默认行和超时转给 `warden-trial.conf`。该条目复用当前默认世代的内核和参数，单独引用试用 initrd。安装前必须核对内核、默认条目及原版引导，先在临时 ESP 验证。其他行仍指向原有世代。普通安装器生成的 `WRDN0001` 不使用试用条目。BootNext 消耗后文件仍保留，切换系统世代前应先取消尚未使用的试启动。

## 恢复与检查

固件入口和 Plymouth 分别由 EFI 变量和 NixOS 世代控制。要同时恢复旧画面，可在原版菜单选安装前的系统世代。长期停用时先运行 `restore`，再移除 [启动模块](../default.nix) 中对 `./warden/live.nix` 的导入并重新构建。专属 ESP 目录不会自动删除。

[安装脚本](install.py) 从实际的 NixOS Type 1 条目读取版本，时间来自系统世代链接。顶部版本显示默认系统信息。数据只存世代文件名和渲染后的图像。测试应使用临时 ESP 与一次性 OVMF 变量文件，核对默认启动、切换世代、Esc、缺失素材和四个时段。Plymouth 测试时让虚拟机内核与固件使用同一 RTC，避免 KVM 宿主时钟覆盖模拟时间。
