# ---
# Module: Beacon Headless Configuration
# Description: 保持无头主机不休眠并在断电恢复后自动启动
# Scope: Host
# ---

{ ... }:

{
  # 与现机保持一致；网络唤醒、显示器和磁盘策略留待服务迁移时单独评估。
  system.activationScripts.postActivation.text = ''
    /usr/bin/pmset -a sleep 0
    /usr/bin/pmset -a autorestart 1
  '';
}
