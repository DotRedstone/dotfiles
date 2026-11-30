# ---
# Module: Hardware - Fingerprint
# Description: Enables fprintd biometric authentication service
# Scope: System
# ---

{ ... }: {
  services.fprintd.enable = true;

  # 保持 SDDM 密码登录，避免指纹跳过 gnome-keyring 自动解锁
  security.pam.services.sddm.fprintAuth = false;
}
