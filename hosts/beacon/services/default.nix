# ---
# Module: Beacon Services Entry
# Description: 登记待迁移服务模块并默认保持关闭
# Scope: Host
# ---

{ ... }:

{
  imports = [
    ./minecraft.nix
    ./ai.nix
  ];

  # 现机服务尚未完成数据、启动方式和访问范围审计，首次切换不得接管。
  services.minecraft-server.enable = false;
  services.beacon-ai.enable = false;
}
