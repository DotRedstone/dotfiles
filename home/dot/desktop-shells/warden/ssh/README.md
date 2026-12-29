# SSH Connections 启动入口

DMS 的 SSH Connections 1.4.6 插件在启动器中使用分号前缀。将插件的终端设置为 `ghostty`，插件自行追加 `-e`。本机设置优先于环境变量 `TERMINAL`。已有的主机别名由 OpenSSH 解析。

[启动补丁](launcher.patch)支持别名、`demo@example.invalid:2222`、`2001:db8::1` 和 `demo@[2001:db8::1]:2222`。直接输入只接受目标，选项应存放在可信的 SSH 配置或插件预设中。自定义命令及保存的选项仍按 shell 语法解释。插件按版本检查，升级后需重新核对。终端类型见 [SSH 自检](../../../ssh/README.md)。

在仓库根目录用已应用补丁的插件运行离线验证。脚本使用模拟历史，不实际启动会话。

```sh
node home/dot/desktop-shells/warden/ssh/check.mjs ~/.config/dms/plugins/sshConnections/sshConnections.qml
```

回退时移除 dms-plugin-patches.nix 的对应激活步骤，再从插件目录对本补丁的绝对路径执行 `git apply -R --check`，通过后执行 `git apply -R` 并重新加载插件。保留个人连接列表。
